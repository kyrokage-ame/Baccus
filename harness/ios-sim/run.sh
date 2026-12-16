#!/bin/sh
set -u
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
APP="${1:-$ROOT/harness/ios-sim/build/Baccus.app}"
OUTDIR="${2:-$ROOT/harness/ios-sim/build/run}"
mkdir -p "$OUTDIR"
LOG="$OUTDIR/baccus-startup.txt"
rm -f "$LOG" "$OUTDIR/screenshot.png" "$OUTDIR/simctl.txt"
xcrun simctl list runtimes available > "$OUTDIR/simctl.txt" 2>&1
xcrun simctl list devices available >> "$OUTDIR/simctl.txt" 2>&1
UDID="$(python3 - <<'PY'
import json, subprocess, sys
def run(args):
    return json.loads(subprocess.check_output(args))
devices = run(["xcrun", "simctl", "list", "devices", "available", "-j"])["devices"]
candidates = []
for runtime, entries in devices.items():
    for entry in entries:
        if entry.get("isAvailable") and "iPhone" in entry["name"]:
            candidates.append((runtime, entry["name"], entry["udid"]))
candidates.sort()
for runtime, name, udid in candidates:
    if "iPhone SE" in name:
        print(udid)
        sys.exit(0)
if candidates:
    print(candidates[0][2])
    sys.exit(0)
types = run(["xcrun", "simctl", "list", "devicetypes", "-j"])["devicetypes"]
runtimes = run(["xcrun", "simctl", "list", "runtimes", "available", "-j"])["runtimes"]
runtimes = [r for r in runtimes if r.get("isAvailable") and "iOS" in r["name"]]
runtimes.sort(key=lambda r: [int(x) for x in r["version"].split(".")])
device_type = None
for entry in types:
    if "iPhone SE" in entry["name"]:
        device_type = entry["identifier"]
        break
if device_type is None:
    for entry in types:
        if "iPhone" in entry["name"]:
            device_type = entry["identifier"]
            break
udid = subprocess.check_output(
    ["xcrun", "simctl", "create", "BaccusHarness",
     device_type, runtimes[0]["identifier"]]).decode().strip()
print(udid)
PY
)"
echo "udid=$UDID" | tee -a "$OUTDIR/simctl.txt"
xcrun simctl boot "$UDID" 2>/dev/null || true
xcrun simctl bootstatus "$UDID" -b
xcrun simctl uninstall "$UDID" app.kyrokage-ame.baccus 2>/dev/null || true
xcrun simctl install "$UDID" "$APP"
LAUNCH_OUT="$(SIMCTL_CHILD_MOZ_BACCUS_STARTUP_LOG="$LOG" \
    xcrun simctl launch "$UDID" app.kyrokage-ame.baccus)"
echo "$LAUNCH_OUT" | tee -a "$OUTDIR/simctl.txt"
PID="$(echo "$LAUNCH_OUT" | sed -n 's/.*: \([0-9][0-9]*\)$/\1/p')"
echo "pid=$PID" | tee -a "$OUTDIR/simctl.txt"
SECONDS_WAITED=0
while [ "$SECONDS_WAITED" -lt 120 ]; do
    if [ -n "$PID" ] && ! kill -0 "$PID" 2>/dev/null; then
        echo "process died after ${SECONDS_WAITED}s" | tee -a "$OUTDIR/simctl.txt"
        break
    fi
    if [ -f "$LOG" ] && grep -q "first frame rendered" "$LOG"; then
        echo "first frame after ${SECONDS_WAITED}s" | tee -a "$OUTDIR/simctl.txt"
        break
    fi
    sleep 2
    SECONDS_WAITED=$((SECONDS_WAITED + 2))
done
sleep 5
xcrun simctl io "$UDID" screenshot "$OUTDIR/screenshot.png" || true
if [ -n "$PID" ] && kill -0 "$PID" 2>/dev/null; then
    echo "process alive" | tee -a "$OUTDIR/simctl.txt"
    ALIVE=1
else
    echo "process not alive" | tee -a "$OUTDIR/simctl.txt"
    ALIVE=0
fi
echo "--- log tail ---"
tail -n 200 "$LOG" 2>/dev/null || echo "no log at $LOG"
STATUS=0
for marker in "backend view added" "backend settings applied" \
    "backend active updated" "first frame rendered"; do
    if [ -f "$LOG" ] && grep -q "$marker" "$LOG"; then
        echo "marker ok: $marker"
    else
        echo "marker missing: $marker"
        STATUS=1
    fi
done
if [ "$ALIVE" != "1" ]; then
    STATUS=1
fi
xcrun simctl terminate "$UDID" app.kyrokage-ame.baccus 2>/dev/null || true
exit "$STATUS"
