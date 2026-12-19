#!/usr/bin/env python3
import json, pathlib, urllib.request
root = pathlib.Path(__file__).resolve().parent.parent
current = "162.0"
url = "https://product-details.mozilla.org/1.0/firefox_versions.json"
try:
    data = json.loads(urllib.request.urlopen(url, timeout=20).read())
except Exception as e:
    print(f"check failed: {e}")
    raise SystemExit(0)
latest = data.get("LATEST_FIREFOX_VERSION", "")
print(f"current {current} latest {latest}")
if latest and latest != current:
    out = root/"build"
    out.mkdir(exist_ok=True)
    (out/"security-update.json").write_text(json.dumps(
        {"current": current, "latest": latest}, indent=2))
    (out/"security-update.md").write_text(
        f"Gecko {current} -> {latest}\n\n"
        "1. Fetch Mozilla source for the new version.\n"
        "2. Reapply patches/gecko/*.patch and sm-nojit.\n"
        "3. Run combo-test workflow.\n"
        "4. Run release workflow.\n")
