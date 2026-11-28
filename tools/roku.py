"""Sideload and inspect the screensaver on a Roku in developer mode.

Reads .secrets/roku.json: {"host": "192.168.x.x", "password": "<dev web server password>"}

  python tools/roku.py install app|screensaver   Build and sideload that target (replaces the other)
  python tools/roku.py screenshot [file] Save a screenshot of the dev app (default out/screenshot.jpg)
  python tools/roku.py keys Home Up ...  Send remote key presses via ECP (port 8060)

Uses curl for HTTP digest auth and multipart upload.
"""
import json
import os
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CFG = json.loads((ROOT / ".secrets" / "roku.json").read_text())
HOST = CFG["host"]
AUTH = ["--digest", "--user", f"rokudev:{CFG['password']}"]
TARGETS = ("app", "screensaver")


def curl(*args):
    result = subprocess.run(["curl", "-sS", "--max-time", "60", *args],
                            capture_output=True, text=True)
    if result.returncode != 0:
        sys.exit(f"curl failed: {result.stderr.strip()}")
    return result.stdout


def install(target):
    if target not in TARGETS:
        sys.exit(f"install target must be one of {TARGETS}")
    subprocess.run(f"npx bsc --project bsconfig.{target}.json", shell=True, cwd=ROOT, check=True)
    zip_path = ROOT / "out" / f"{target}.zip"
    out = curl(*AUTH, "-F", "mysubmit=Install", "-F", f"archive=@{zip_path}",
               f"http://{HOST}/plugin_install")
    # The installer returns HTML; surface its status messages.
    for marker in ("Install Success", "Identical to previous version", "Install Failure",
                   "Failed", "Unauthorized"):
        if marker in out:
            print(marker)
            return
    print(out[-2000:])


def screenshot(path=None):
    dest = Path(path) if path else ROOT / "out" / "screenshot.jpg"
    out = curl(*AUTH, "-F", "mysubmit=Screenshot", f"http://{HOST}/plugin_inspect")
    # Page references the image as pkgs/dev.jpg or dev.png with a cache-buster.
    ext = "png" if "dev.png" in out else "jpg"
    curl(*AUTH, "-o", str(dest), f"http://{HOST}/pkgs/dev.{ext}?t={int(time.time())}")
    print(dest)


def keys(names):
    for name in names:
        code = curl("-d", "", "-o", os.devnull, "-w", "%{http_code}",
                    f"http://{HOST}:8060/keypress/{name}")
        if code != "200":
            sys.exit(f"keypress {name} failed: HTTP {code} (check Settings > System > "
                     "Advanced system settings > Control by mobile apps)")
        time.sleep(0.6)


if __name__ == "__main__":
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    cmd, rest = sys.argv[1], sys.argv[2:]
    if cmd == "install":
        install(rest[0] if rest else "")
    elif cmd == "screenshot":
        screenshot(rest[0] if rest else None)
    elif cmd == "keys":
        keys(rest)
    else:
        sys.exit(__doc__)
