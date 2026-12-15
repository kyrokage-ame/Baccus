#!/bin/sh
set -u
HERE=$(cd "$(dirname "$0")/.." && pwd)
SRC=$(realpath -m "${1:-gecko}")
OBJ=$(realpath -m "${2:-obj-linux-x86_64}")
OUT=$(realpath -m "${3:-results}")
JOBS=${JOBS:-$(nproc)}
JS="$OBJ/dist/bin/js"
JSAPI="$OBJ/dist/bin/jsapi-tests"
mkdir -p "$OUT"
WRAP=""
if [ -n "${QEMU:-}" ]; then
  WRAP="$QEMU ${QEMU_LD_PREFIX:+-L $QEMU_LD_PREFIX}"
  printf '#!/bin/sh\nexec %s "%s" "$@"\n' "$WRAP" "$JS" > "$OUT/js"
  chmod +x "$OUT/js"
  JS="$OUT/js"
fi
export MOZ_JS_NOJIT_TIER=1
ARGS="--portable-baseline-eager"
cd "$SRC"
python3 js/src/jit-test/jit_test.py --no-progress --format=automation -j"$JOBS" --timeout=300 \
  --jitflags=none --args="$ARGS" --write-failures="$OUT/jit-tests.failures" "$JS" \
  > "$OUT/jit-tests.log" 2>&1
tail -3 "$OUT/jit-tests.log"
python3 js/src/tests/jstests.py --wpt=disabled --no-progress --format=automation -j"$JOBS" \
  --timeout=300 --jitflags=none --args="$ARGS" --failure-file="$OUT/jstests.failures" "$JS" \
  > "$OUT/jstests.log" 2>&1
grep -o "^TEST-[A-Z-]*" "$OUT/jstests.log" | sort | uniq -c
if [ -x "$JSAPI" ]; then
  if [ -n "$WRAP" ]; then $WRAP "$JSAPI" > "$OUT/jsapi-tests.log" 2>&1; else "$JSAPI" > "$OUT/jsapi-tests.log" 2>&1; fi
  grep -cE "^TEST-PASS" "$OUT/jsapi-tests.log"
  grep -E "^TEST-UNEXPECTED" "$OUT/jsapi-tests.log"
fi
