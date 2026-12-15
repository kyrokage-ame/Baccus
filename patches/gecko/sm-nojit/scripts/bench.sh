#!/bin/sh
set -u
HERE=$(cd "$(dirname "$0")/.." && pwd)
JS=$(realpath "${1:?path to patched js}")
STOCK_PBL=${STOCK_PBL:-}
RUNS=${RUNS:-5}
OCT="$HERE/bench/octane"
run() {
  name=$1; shift
  for t in loop array prop alloc fib string closure sort; do
    best=""
    i=0
    while [ $i -lt "$RUNS" ]; do
      v=$("$@" "$HERE/bench/micro.js" $t 2>/dev/null | awk '{print $2}')
      if [ -z "$best" ] || [ "$(echo "$v < $best" | bc)" = 1 ]; then best=$v; fi
      i=$((i + 1))
    done
    printf '%s\t%s\t%s\n' "$name" "$t" "$best"
  done
  if [ -d "$OCT" ]; then
    for b in richards deltablue raytrace crypto navier-stokes splay earley-boyer box2d; do
      best=""
      i=0
      while [ $i -lt "$RUNS" ]; do
        v=$(cd "$OCT" && "$@" "$HERE/bench/octane-one.js" $b.js 2>/dev/null | awk 'NR==1{print $2}')
        if [ -z "$best" ] || [ "$(echo "$v > $best" | bc)" = 1 ]; then best=$v; fi
        i=$((i + 1))
      done
      printf '%s\t%s\t%s\n' "$name" "$b" "$best"
    done
  fi
}
run new env MOZ_JS_NOJIT_TIER=1 "$JS" --portable-baseline-eager
run new-auto env MOZ_JS_NOJIT_TIER=1 "$JS"
run cpp-interp env MOZ_JS_NOJIT_TIER=1 "$JS" --no-portable-baseline
if [ -n "$STOCK_PBL" ]; then run stock-pbl "$STOCK_PBL" --portable-baseline --portable-baseline-eager; fi
run blinterp "$JS" --no-baseline --no-ion
run baseline-jit "$JS" --no-ion
run full-jit "$JS"
