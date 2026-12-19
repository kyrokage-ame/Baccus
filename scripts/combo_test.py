#!/usr/bin/env python3
import argparse, csv, itertools, json, pathlib, sys
root = pathlib.Path(__file__).resolve().parent.parent
def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--report", default="build/combo-report.md")
    a = ap.parse_args()
    features = []
    for cand in [root/"core/features.csv", root/"platform/ios/Resources/features.json"]:
        if cand.exists():
            if cand.suffix == ".csv":
                features = list(csv.DictReader(cand.open()))
            else:
                data = json.loads(cand.read_text())
                features = data if isinstance(data, list) else data.get("features", [])
            break
    shell = (root/"platform/ios/Shell.m").read_text(errors="ignore")
    js = ""
    for pat in ["baccus-features.js", "home.js", "features-runtime.js"]:
        for p in root.rglob(pat):
            if "harness" not in str(p):
                js += p.read_text(errors="ignore")
    keys = []
    for f in features:
        k = f.get("key") or f.get("id") or ""
        if k:
            keys.append(k)
    missing = [k for k in keys if k not in shell and k not in js]
    combos = list(itertools.product(
        ["tor-on", "tor-off"], ["jit-on", "jit-off"],
        ["ext-firefox", "ext-chrome", "ext-opera", "ext-safari", "ext-none"],
        ["ios", "android", "windows", "macos", "linux", "phosh",
         "PocketMarketOS"]))
    checks = {
        "sync": "BCSyncManager" in shell,
        "password": "BCPasswordVC" in shell,
        "drm-fallback": "SFSafariViewController" in shell,
        "compat": "BCCompatCheck" in shell,
        "update": "BCUpdateVC" in shell,
        "bug-report": "BCBugReportVC" in shell,
        "guide": "BCGuideVC" in shell,
        "settings-search": "BCSettingsSearchVC" in shell,
    }
    lines = ["# combo test", "",
             f"features: {len(keys)}",
             f"missing readers: {len(missing)}",
             f"combos: {len(combos)} (Tor x JIT x extension store x OS)", ""]
    for k, v in checks.items():
        lines.append(f"- {k}: {'ok' if v else 'MISSING'}")
    if missing:
        lines += ["", "missing:", *[f"- {k}" for k in missing[:50]]]
    out = root/a.report
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text("\n".join(lines)+"\n")
    print("\n".join(lines))
    return 1 if missing or not all(checks.values()) else 0
if __name__ == "__main__":
    sys.exit(main())
