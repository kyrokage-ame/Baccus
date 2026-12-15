# sm-nojit

[Top](../README-EN.md) / [Gecko](gecko.md)

sm-nojit is an original work by the Baccus author, written earlier and previously unpublished. It is not third-party or prebuilt. It is a no-JIT acceleration layer built on SpiderMonkey's Portable Baseline Interpreter (PBL), for running JavaScript faster than the stock interpreter where JIT is unavailable. License: MPL-2.0 ([LICENSE](../LICENSE), [NOTICE](../NOTICE)).

## How it works

- It switches to the new layer automatically where JIT is unavailable (executable-memory allocation failure, W^X, iOS, CPUs without JIT support), with `MOZ_JS_NOJIT_TIER=1`, or with `javascript.options.disable_jit=true`. Otherwise the normal JIT runs.
- Build condition: both `--enable-portable-baseline-interp` and `--enable-jit` are required. With only the former, JIT is disabled by default and there is no automatic switching with the normal JIT.
- Settings path: "JIT off" directly under Tor in Baccus settings (off by default). Turning it on switches `javascript.options.disable_jit` and related prefs. The pref is read before JS engine initialization and cannot be undone in that process, so it takes effect from the next process; a full switch needs an app restart. Android also uses `GeckoRuntimeSettings.setJavaScriptJitEnabled` from the self-built GeckoView (the official AAR has no such method).
- It does not reach JIT speed. Where JIT is available, the normal JIT is faster. The new layer raises the fallback when JIT is unavailable, instead of dropping to the stock interpreter.

## Original and port

| | Original | Port |
|---|---|---|
| Target | Firefox ESR 153.9.0 (FIREFOX_153_9_0esr_RELEASE, ddb95fa1bb32) | Gecko 162.0 (official Mozilla firefox-162.0.source.tar.xz) |
| Location | `patches/gecko/sm-nojit/original/` (unmodified) | `patches/gecko/0022` to `0026` |
| Patches | 4 patches, 0001 to 0004 | 0022 to 0025 correspond to original 0001 to 0004; 0026 is for Baccus mozconfigs and has no original counterpart |
| Results | `original/results/` | `patches/gecko/sm-nojit/results/` |

The original is not applied to 162.0. Hand fixes made during the port are recorded in `patches/gecko/sm-nojit/PORT-162.md`. `mozconfigs/`, `bench/`, and `scripts/` directly under `patches/gecko/sm-nojit/` are copied from the original and used in the same form on 162.0. The mapping table is in `patches/gecko/sm-nojit/README.md`.

## Measurements (162.0 port)

Conditions: Linux x86_64, SpiderMonkey alone (js shell built from source with the 25 Baccus patches applied), 8 micro benchmarks and 8 Octane-style benchmarks, best of 5 runs. Machine load average was around 1 to 5 during measurement, so absolute values run slow; read the ratios within the same conditions. Raw data: `patches/gecko/sm-nojit/results/bench-linux-x86_64-162.tsv`. Speed on real devices (iPhone 7, Android) is unverified.

Geometric-mean ratios (new layer divided by the comparison; above 1 means the new layer is faster):

| Comparison | Micro (8) | Octane-style (8) |
|---|---:|---:|
| Stock interpreter (cpp-interp) | 1.63x | 1.85x |
| blinterp | 0.79x (new layer slower) | 1.19x |
| Baseline JIT | new layer takes 1.56x the time | 0.88x |
| Full JIT | new layer takes about 5.9x the time | 0.21x |

Examples: Octane richards scores new 537 / stock interpreter 228 / blinterp 745 / baseline JIT 1361. Micro fib (ms, lower is better) is new 216.5 / stock interpreter 478.6 / blinterp 123.7 / baseline JIT 47.8. Micro sort alone is slower than the stock interpreter (0.87x). alloc, fib, and closure are faster on blinterp.

The original (ESR 153.9) measured 1.58x geometric mean on micro and 1.80x on Octane versus the stock interpreter (`original/results/bench-linux-x86_64.tsv`). The 162.0 port is at about the same level.

## Known failures

- Original (ESR 153.9): 18 jit-tests failures (`original/results/jit-tests-failures.txt`), 453 lines of jsapi-tests failures (`original/results/jsapi-tests-failures.txt`).
- Re-run on the 162.0 port:
  - jsapi-tests (`MOZ_JS_NOJIT_TIER=1`, all 992 tests run one by one): 455 failures, all segfaults. 438 are JIT ABI tests and 17 are others. The 17 others match the original by name. The JIT ABI difference comes from upstream test-list changes; no new kind of failure appeared. List: `patches/gecko/sm-nojit/results/jsapi-tests-failures-162.txt`. With JIT enabled, the same tests pass in the range spot-checked.
  - jit-tests (`MOZ_JS_NOJIT_TIER=1`, `--jitflags=none --args=--portable-baseline-eager`, full run): PASS 14551, FAIL 24, TIMEOUT 0, SKIP 291. Of the original 18 failures, 1 file was deleted in 162.0 and the remaining 17 all reproduce. Of the 7 new ones, 3 were killed for memory (exit code -9) and 4 are assertion failures in JIT-hint/profiler code that assumes JIT frames, the same kind as the known failures. List: `patches/gecko/sm-nojit/results/jit-tests-failures-162.txt`.
- No comparison against stock PBL (unmodified) has been measured. Browser-level behavior and device startup/speed status per target are in the table in [gecko.md](gecko.md).

## Porting and reuse

### Applying to 162.0 (the normal Baccus procedure)

```sh
sh scripts/fetch-gecko.sh 162.0 gecko
sh scripts/apply-gecko-patches.sh gecko
sh scripts/verify-gecko-patches.sh gecko
```

To use sm-nojit alone, apply `patches/gecko/0022` to `0025` in order to a pristine 162.0 tree and put both `--enable-jit` and `--enable-portable-baseline-interp` in the mozconfig (0026 targets Baccus `.mozconfig.baccus*` files; writing the same two lines in your own mozconfig replaces it). Some context in 0022 assumes the earlier Baccus patches are already applied, so when applying it alone, fix any rejects as described below.

### Building SpiderMonkey alone and measuring

```sh
cd patches/gecko/sm-nojit
sh scripts/fetch-octane.sh
sh scripts/build.sh linux-x86_64 <path to gecko-162.0>
MOZ_JS_NOJIT_TIER=1 obj-linux-x86_64/dist/bin/js script.js
sh scripts/bench.sh <path to js>
sh scripts/test.sh <path to gecko-162.0> <objdir> <output dir>
```

- `scripts/build.sh <target> [gecko]`: builds with `mozconfigs/<target>`. Targets: linux-x86_64, linux-aarch64, linux-x86, linux-arm, linux-riscv64, linux-loongarch64, android-aarch64, android-arm, android-x86, android-x86_64, fenix-aarch64, browser-linux, macos-aarch64, macos-x86_64, windows-x86_64, windows-x86, windows-aarch64, ios-aarch64, ios-sim-aarch64. `mozconfigs/app/` holds 15 application mozconfigs (unverified templates; no per-target SDK/toolchain settings). Only the Linux x86_64 SpiderMonkey build is confirmed; the rest are unverified.
- `scripts/bench.sh <js>`: measures the 8 micro and 8 Octane-style benchmarks. `RUNS` sets the run count (default 5, best value kept); `STOCK_PBL=<unmodified PBL js>` adds a comparison. Octane itself is fetched by `scripts/fetch-octane.sh` (not bundled; see [NOTICE](../NOTICE) for its license).
- `scripts/test.sh [gecko] [objdir] [out]`: runs jit-tests, jstests, and jsapi-tests with `MOZ_JS_NOJIT_TIER=1` and writes failure lists to the output directory. For aarch64, use `QEMU=qemu-aarch64-static QEMU_LD_PREFIX=/usr/aarch64-linux-gnu`.
- For the original (ESR 153.9), `original/fetch.sh` fetches the ESR tree and applies the patches; build and measurement use the same script form (`original/README.md`).

### Porting to another version

1. Fetch the official source for the target version and apply 0022 first (the new layer, 13 files under js/src). Fix context-only rejects against the surrounding code.
2. Places where meaning changed need hand fixes. In the 162.0 port these were: IC handler selection in BaselineCacheIRCompiler, generator resume and the PBL stack check in EnterJit, the executable-memory probe and fallback in JitContext, AfterYield in PortableBaselineInterpret, disable_jit reading in nsXPConnect, the insertion point in StaticPrefList.yaml, api.txt ordering and the api-version sha1 in GeckoView, and formatting on the Fenix side. Check the same places on other versions. Details: `patches/gecko/sm-nojit/PORT-162.md`.
3. Apply 0023 (pref), 0024 (GeckoView setting), and 0025 (Fenix toggle). Without Fenix, 0025 is unnecessary; the pref and the GeckoView setting are the equivalents.
4. Put both `--enable-jit` and `--enable-portable-baseline-interp` in the mozconfig.
5. Build SpiderMonkey alone and check that the same script produces identical output with JIT enabled, with `MOZ_JS_NOJIT_TIER=1`, and with `--no-jit-backend --portable-baseline-eager`.
6. Measure with `scripts/bench.sh`, take failure lists with `scripts/test.sh`, and compare against the known-failure lists above to confirm no new kind of failure appeared. Run jsapi-tests one test at a time; in a single process it segfaults at the first JIT ABI test and stops.
7. Keep the ported patches, measurements, and failure lists labeled with the target version. Do not mix the original and the port.

## License

sm-nojit is MPL-2.0. Because it modifies SpiderMonkey files, the modified files and the patches are MPL-2.0. Gecko itself is not in this repository; fetching the official source and applying patches does not change the license of the fetched source or of the modified files, which stays MPL-2.0. The per-file breakdown and how to obtain source for binaries are in [NOTICE](../NOTICE).
