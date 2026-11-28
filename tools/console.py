"""Stream the Roku BrightScript debug consoles (8085 = app/settings, 8087 = screensaver).

  python tools/console.py [seconds]   Print console output from both ports for N seconds (default 120).
"""
import json
import select
import socket
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
HOST = json.loads((ROOT / ".secrets" / "roku.json").read_text())["host"]
duration = float(sys.argv[1]) if len(sys.argv) > 1 else 120

socks = {}
for port in (8085, 8087):
    try:
        socks[socket.create_connection((HOST, port), timeout=5)] = port
    except OSError as e:
        print(f"[{port}] connect failed: {e}", flush=True)

end = time.time() + duration
while socks and time.time() < end:
    ready, _, _ = select.select(list(socks), [], [], 1)
    for s in ready:
        data = s.recv(4096)
        if not data:
            print(f"[{socks[s]}] closed", flush=True)
            del socks[s]
            continue
        for line in data.decode("utf-8", "replace").splitlines():
            if line.strip():
                print(f"[{socks[s]}] {line}", flush=True)
