#!/bin/sh
set -eu
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
ISIM="${ISIM:-isim}"
APP="${1:-$ROOT/harness/isim/build/Baccus.app}"
OUT="${2:-$ROOT/harness/isim/build/run}"
rm -rf "$OUT"
mkdir -p "$OUT"
ISIM_DATA="$OUT/data" timeout 60 "$ISIM" run "$APP" --headless \
    --device iphonese --os 17 \
    --script "wait 5; shot $OUT/baccus-isim.png; quit" \
    > "$OUT/run.log" 2>&1
for marker in \
    "backend view added" \
    "backend settings applied" \
    "backend active updated" \
    "first frame rendered"
do
    grep -F "$marker" "$OUT/run.log" >/dev/null
done
test -s "$OUT/baccus-isim.png"
grep -E "backend view added|backend settings applied|backend active updated|first frame rendered" \
    "$OUT/run.log" | head -20
ls -lh "$OUT/baccus-isim.png" "$OUT/run.log"
