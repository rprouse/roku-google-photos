"""Manual test harness for Google OAuth device flow + Google Photos Ambient API.

Subcommands (run from repo root):
  start   Request a device code (prints the URL and code to enter).
  finish  Poll until the code is approved; saves tokens to .secrets/token.json.
  device  Create an Ambient device (or show the saved one) and print its settingsUri.
  media   List media items for the saved device.
  delete  Delete the saved Ambient device.

Uses only the Python standard library. Secrets live in .secrets/ (git-ignored).
"""
import json
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
import uuid
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SECRETS = ROOT / ".secrets"
OAUTH = SECRETS / "oauth.json"
PENDING = SECRETS / "pending.json"
TOKEN = SECRETS / "token.json"
DEVICE = SECRETS / "device.json"

SCOPE = "https://www.googleapis.com/auth/photosambient.mediaitems"
DEVICE_CODE_URL = "https://oauth2.googleapis.com/device/code"
TOKEN_URL = "https://oauth2.googleapis.com/token"
API = "https://photosambient.googleapis.com/v1"


def load(path):
    return json.loads(path.read_text())


def save(path, data):
    path.write_text(json.dumps(data, indent=2))


def http(method, url, form=None, body=None, token=None):
    headers = {}
    data = None
    if form is not None:
        data = urllib.parse.urlencode(form).encode()
        headers["Content-Type"] = "application/x-www-form-urlencoded"
    elif body is not None:
        data = json.dumps(body).encode()
        headers["Content-Type"] = "application/json"
    if token:
        headers["Authorization"] = f"Bearer {token}"
    req = urllib.request.Request(url, data=data, headers=headers, method=method)
    try:
        with urllib.request.urlopen(req) as resp:
            text = resp.read().decode()
            return resp.status, (json.loads(text) if text else {})
    except urllib.error.HTTPError as e:
        text = e.read().decode()
        try:
            return e.code, json.loads(text)
        except ValueError:
            return e.code, {"raw": text}


def access_token():
    """Return a valid access token, refreshing if needed."""
    tok = load(TOKEN)
    if tok.get("expires_at", 0) > time.time() + 60:
        return tok["access_token"]
    cfg = load(OAUTH)
    status, resp = http("POST", TOKEN_URL, form={
        "client_id": cfg["client_id"],
        "client_secret": cfg["client_secret"],
        "refresh_token": tok["refresh_token"],
        "grant_type": "refresh_token",
    })
    if status != 200:
        sys.exit(f"Refresh failed ({status}): {json.dumps(resp, indent=2)}")
    tok["access_token"] = resp["access_token"]
    tok["expires_at"] = time.time() + resp.get("expires_in", 3600)
    save(TOKEN, tok)
    return tok["access_token"]


def cmd_start():
    cfg = load(OAUTH)
    status, resp = http("POST", DEVICE_CODE_URL, form={
        "client_id": cfg["client_id"],
        "scope": SCOPE,
    })
    if status != 200:
        sys.exit(f"Device code request FAILED ({status}):\n{json.dumps(resp, indent=2)}")
    resp["requested_at"] = time.time()
    save(PENDING, resp)
    print("Scope accepted for device flow.")
    print(f"Go to:      {resp.get('verification_url') or resp.get('verification_uri')}")
    print(f"Enter code: {resp['user_code']}")
    print(f"Expires in: {resp['expires_in']}s")


def cmd_finish():
    cfg = load(OAUTH)
    p = load(PENDING)
    interval = p.get("interval", 5)
    deadline = p["requested_at"] + p["expires_in"]
    while time.time() < deadline:
        status, resp = http("POST", TOKEN_URL, form={
            "client_id": cfg["client_id"],
            "client_secret": cfg["client_secret"],
            "device_code": p["device_code"],
            "grant_type": "urn:ietf:params:oauth:grant-type:device_code",
        })
        if status == 200:
            resp["expires_at"] = time.time() + resp.get("expires_in", 3600)
            save(TOKEN, resp)
            PENDING.unlink(missing_ok=True)
            print("Authorized. Granted scope:", resp.get("scope"))
            print("Refresh token received:", "refresh_token" in resp)
            return
        err = resp.get("error")
        if err == "authorization_pending":
            time.sleep(interval)
        elif err == "slow_down":
            interval += 5
            time.sleep(interval)
        else:
            sys.exit(f"Token request FAILED ({status}):\n{json.dumps(resp, indent=2)}")
    sys.exit("Device code expired; run 'start' again.")


def cmd_device():
    token = access_token()
    if DEVICE.exists():
        dev_id = load(DEVICE)["id"]
        status, resp = http("GET", f"{API}/devices/{dev_id}", token=token)
    else:
        url = f"{API}/devices?requestId={uuid.uuid4()}"
        status, resp = http("POST", url, body={"displayName": "Roku Screensaver (test)"}, token=token)
        if status == 200:
            save(DEVICE, resp)
    print(f"HTTP {status}")
    print(json.dumps(resp, indent=2))


def cmd_media():
    token = access_token()
    dev_id = load(DEVICE)["id"]
    url = f"{API}/mediaItems?" + urllib.parse.urlencode({"deviceId": dev_id, "pageSize": 100})
    status, resp = http("GET", url, token=token)
    print(f"HTTP {status}")
    items = resp.get("mediaItems", [])
    if status != 200:
        print(json.dumps(resp, indent=2))
        return
    print(f"{len(items)} items (nextPageToken: {'yes' if resp.get('nextPageToken') else 'no'})")
    for it in items[:10]:
        mf = it.get("mediaFile", {})
        md = mf.get("mediaFileMetadata", {})
        print(f"  {mf.get('mimeType')} {md.get('width')}x{md.get('height')}  {mf.get('baseUrl', '')[:70]}...")
    if items:
        # Check whether baseUrl needs an Authorization header.
        base = items[0]["mediaFile"]["baseUrl"] + "=w1920-h1080"
        for label, tok in (("no auth", None), ("bearer", token)):
            req = urllib.request.Request(base, headers={"Authorization": f"Bearer {tok}"} if tok else {})
            try:
                with urllib.request.urlopen(req) as r:
                    print(f"  baseUrl fetch ({label}): {r.status} {r.headers.get('Content-Type')} {len(r.read())} bytes")
            except urllib.error.HTTPError as e:
                print(f"  baseUrl fetch ({label}): HTTP {e.code}")


def cmd_delete():
    token = access_token()
    dev_id = load(DEVICE)["id"]
    status, resp = http("DELETE", f"{API}/devices/{dev_id}", token=token)
    print(f"HTTP {status}", json.dumps(resp))
    if status == 200:
        DEVICE.unlink()


if __name__ == "__main__":
    cmds = {"start": cmd_start, "finish": cmd_finish, "device": cmd_device,
            "media": cmd_media, "delete": cmd_delete}
    if len(sys.argv) != 2 or sys.argv[1] not in cmds:
        sys.exit(__doc__)
    cmds[sys.argv[1]]()
