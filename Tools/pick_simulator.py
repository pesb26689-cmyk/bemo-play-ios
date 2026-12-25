#!/usr/bin/env python3
"""Print the newest available iPhone simulator as GITHUB_OUTPUT lines."""
import json
import re
import subprocess
import sys


def version_key(runtime):
    found = re.findall(r"iOS-(\d+)-(\d+)", runtime)
    return (int(found[0][0]), int(found[0][1])) if found else (0, 0)


def main():
    data = json.loads(subprocess.check_output(["xcrun", "simctl", "list", "devices", "available", "--json"]))
    best = None
    for runtime in sorted(data["devices"], key=version_key, reverse=True):
        if "iOS" not in runtime:
            continue
        for device in data["devices"][runtime]:
            if not device.get("name", "").startswith("iPhone"):
                continue
            if device.get("isAvailable") is False:
                continue
            best = (runtime, device)
            break
        if best:
            break
    if not best:
        print("udid=")
        return 1
    runtime, device = best
    print("udid=" + device["udid"])
    print("name=" + device["name"])
    print("runtime=" + runtime.split(".")[-1])
    print("model=" + device.get("deviceTypeIdentifier", "").split(".")[-1])
    return 0


if __name__ == "__main__":
    sys.exit(main())
