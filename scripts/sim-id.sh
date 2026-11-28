#!/usr/bin/env bash
# Prints the UDID of the Simulator named $1 on the newest iOS runtime installed.
set -euo pipefail
name="${1:-iPhone 16 Pro}"
xcrun simctl list devices available -j | /usr/bin/python3 -I -c '
import json, sys
name = sys.argv[1]
devices = json.load(sys.stdin)["devices"]
def version(runtime):
    tail = runtime.rsplit(".", 1)[-1]
    return [int(p) for p in tail.split("-")[1:] if p.isdigit()] if tail.startswith("iOS-") else None
best = None
for runtime, items in devices.items():
    v = version(runtime)
    if v is None:
        continue
    for d in items:
        if d["name"] == name and (best is None or v > best[0]):
            best = (v, d["udid"])
if best is None:
    sys.exit(f"No available Simulator named {name!r}. Set SIM=\"<name>\" (xcrun simctl list devices).")
print(best[1])
' "$name"
