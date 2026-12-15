#!/usr/bin/env python3
import os
import subprocess
import sys

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
JS = os.path.realpath(sys.argv[1])
RUNS = int(os.environ.get("RUNS", "5"))
OCT = os.path.join(HERE, "bench", "octane")
MICRO = ["loop", "array", "prop", "alloc", "fib", "string", "closure", "sort"]
OCTANE = ["richards", "deltablue", "raytrace", "crypto", "navier-stokes",
          "splay", "earley-boyer", "box2d"]


def run_one(cmd, cwd=None, env=None):
    out = subprocess.run(cmd, cwd=cwd, env=env, capture_output=True,
                         text=True)
    return out.stdout.strip().splitlines()


def bench(name, cmd, env):
    for t in MICRO:
        best = None
        for _ in range(RUNS):
            lines = run_one(cmd + [os.path.join(HERE, "bench", "micro.js"), t],
                            env=env)
            if not lines:
                continue
            v = float(lines[0].split()[1])
            if best is None or v < best:
                best = v
        print(f"{name}\t{t}\t{best}", flush=True)
    if os.path.isdir(OCT):
        for b in OCTANE:
            best = None
            for _ in range(RUNS):
                lines = run_one(
                    cmd + [os.path.join(HERE, "bench", "octane-one.js"),
                           b + ".js"],
                    cwd=OCT, env=env)
                if not lines:
                    continue
                v = float(lines[0].split()[1])
                if best is None or v > best:
                    best = v
            print(f"{name}\t{b}\t{int(best) if best == int(best) else best}",
                  flush=True)


def main():
    base = dict(os.environ)
    nojit = dict(base, MOZ_JS_NOJIT_TIER="1")
    bench("new", [JS, "--portable-baseline-eager"], nojit)
    bench("new-auto", [JS], nojit)
    bench("cpp-interp", [JS, "--no-portable-baseline"], nojit)
    stock = os.environ.get("STOCK_PBL")
    if stock:
        bench("stock-pbl",
              [os.path.realpath(stock), "--portable-baseline",
               "--portable-baseline-eager"], base)
    bench("blinterp", [JS, "--no-baseline", "--no-ion"], base)
    bench("baseline-jit", [JS, "--no-ion"], base)
    bench("full-jit", [JS], base)


if __name__ == "__main__":
    main()
