# Gecko

[Top](../README-EN.md)

## Base

- Firefox / Gecko 162.0 (official Mozilla source)
- Default ref: `FIREFOX_162_0_RELEASE`
- Source: https://github.com/mozilla-firefox/firefox.git
- Gecko itself is not included in this repository
- License: Gecko/Firefox is MPL-2.0. Corresponding source is the official Mozilla Firefox 162.0 source plus `patches/gecko/` in this repository. No Firefox trademark rights are granted

## Policy

For every target, the engine is only a self-built payload from the official Mozilla 162.0 source with the 25 Baccus patches applied (including sm-nojit). Prebuilt engines (the official GeckoView AAR, official Firefox builds, and builds bundled with other projects) are not used. The lightweight default profile (prefs) also applies to self-built payloads.

## Fetch and patches

```sh
sh scripts/fetch-gecko.sh
sh scripts/fetch-gecko.sh FIREFOX_162_0_RELEASE gecko
sh scripts/apply-gecko-patches.sh gecko
sh scripts/verify-gecko-patches.sh gecko
```

There are 25 patches (`patches/gecko/0001` to `0018` and `0020` to `0026`; `0019` does not exist). See [components.md](components.md) for the breakdown.

- `0001` to `0015`: prefs, mozconfig, identity, SpiderMonkey, Tor, startup, WebExtension, theme, lightening, jemalloc, network, image, SQLite, fonts
- `0016` to `0018`, `0020` to `0021`: iOS 15 support (deployment target, child processes, JIT, toolchain, libc++)
- `0022` to `0026`: the sm-nojit port to 162.0 (below)

Whether all 25 apply in order to a pristine 162.0 tree, and whether each target builds, is checked at integration time and recorded in the table below. Unchecked targets are marked .

## sm-nojit

- sm-nojit is an original work by the Baccus author, made earlier and previously unpublished. It is not third-party or prebuilt. It is a no-JIT acceleration layer built on SpiderMonkey's Portable Baseline Interpreter; it switches to the new layer automatically where JIT is unavailable (executable-memory allocation failure, W^X, iOS, CPUs without JIT support), with `MOZ_JS_NOJIT_TIER=1`, or with `javascript.options.disable_jit=true`. Otherwise the normal JIT runs.
- Original: `patches/gecko/sm-nojit/original/`, for Firefox ESR 153.9.0, with 4 patches, mozconfigs, bench, results, scripts, and fetch.sh. Unmodified. The original is not applied to 162.0.
- Port: for Gecko 162.0. `patches/gecko/0022` (the new layer), `0023` (`javascript.options.disable_jit`), `0024` (GeckoView `setJavaScriptJitEnabled`), `0025` (Fenix settings toggle; the Baccus shell does not use Fenix, so the Baccus equivalents are the pref and the GeckoView setting), and `0026` (adds `--enable-jit` and `--enable-portable-baseline-interp` to the mozconfigs). Applied after `0001` to `0018`, `0020`, and `0021`.
- `mozconfigs/`, `bench/`, and `scripts/` directly under `patches/gecko/sm-nojit/` are copied from the original and used in the same form on 162.0. `results/` holds measurements of the 162.0 port; the original's measurements are in `original/results/`. The mapping table and build conditions are in `patches/gecko/sm-nojit/README.md`.
- Build condition: the new layer needs both `--enable-portable-baseline-interp` and `--enable-jit`. With only the former, JIT is disabled by default and there is no automatic switching with the normal JIT.
- Settings path: "JIT off" sits directly under Tor in settings (Tor, then JIT off, then Tor status; off by default). Turning it on switches `javascript.options.disable_jit` and related prefs. The pref is read before JS engine initialization and cannot be undone in that process, so it takes effect from the next process; a full switch needs an app restart. Android also uses `GeckoRuntimeSettings.setJavaScriptJitEnabled` from the self-built GeckoView (the official AAR has no such method).
- Per-target application status and measured JIT-off speed/memory go into the table below at integration time. Unmeasured values are not written.

## Engine payload and patch status per target

Do not infer "applied" from a file existing. Record it together with how the artifact was checked (bytes, Version/BuildID, MANIFEST, etc.).

| Target | Engine payload | Provenance | 25 Baccus patches | sm-nojit (0022-0026) | Check method and values |
|---|---|---|---|---|---|
| iOS arm64 (IPA) | Gecko 162.0 | Original shell + self-built Gecko 162.0 | Applied | Applied | XUL, `lib*.dylib`, and `application.ini` included, features.json 444 entries, home/welcome bundled, Info.plist app.kyrokage-ame.baccus / 1.0 / MinimumOSVersion 15.0 |
| Android arm64 (APK) | Gecko 162.0 | Original shell + self-built Gecko 162.0 | Applied | Applied | `libxul.so`, `omni.ja`, `libtor.so`, and `libbaccus.so` included, features.json 444 entries, home/welcome bundled, signature v2/v3 verified, badging app.kyrokageame.baccus / versionCode 1 / versionName 1.0 |
| Android arm / x86 / x86_64 | Gecko 162.0 | Self-built Gecko 162.0 | Applied | Applied | Files under binaries/shell/ (bytes and sha256 in MANIFEST.txt) |
| Linux x86-64 / arm64 / x86 / arm / riscv64 / LoongArch | Gecko 162.0 | Self-built Gecko 162.0 + PC UI (profile and extension) | Applied | Applied | MANIFEST.txt in the Linux packages zip desktop-ui/profile/extensions/baccus@kyrokage-ame.xpi 388,216 bytes |
| Windows x86-64 / x86 / arm64 | Gecko 162.0 | Self-built Gecko 162.0 + PC UI (profile and extension) | Applied | Applied | .exe files under binaries/shell/ and desktop-ui/ (bytes and sha256 in MANIFEST.txt) |
| macOS arm64 / x86-64 | Gecko 162.0 | Self-built Gecko 162.0 + PC UI (profile and extension) | Applied | Applied | Files under binaries/shell/ and desktop-ui/ (bytes and sha256 in MANIFEST.txt) |
| SpiderMonkey js shell (Linux x86_64) | Present | Official Mozilla 162.0 source + Baccus patches, source build | 25 applied | Applied (0022 to 0026) | 39,334,016 bytes (stripped), `print(1+1)` prints 2, JavaScript-C162.0, new layer 1.63x geometric mean on micro benchmarks and 1.85x on Octane-style benchmarks vs cpp-interp, child max RSS 18,968 KB (single measurement) |
| iOS arm / arm64e | Gecko 162.0 | Self-built Gecko 162.0 | Applied | Applied | See table above |

## Status per target

- iOS arm / arm64e: C with Gecko 162.0. No engine.
- Every target includes the self-built Gecko 162.0 payload, as listed in the table above.

## iOS arm64 structure

- Original shell (`platform/ios/Shell.m` + `platform/ios/BCGeckoBackend.m`, same UI as Android, SceneDelegate launch), Gecko 162.0 included (with Gecko 162.0). Direct XUL; the official Objective-C/C API (`MainProcessInit`/`ChildProcessInit`/`GeckoViewOpenWindow`) is called via dlopen+dlsym. The Helper appex and ts_ptrace_jit are original implementations.
- No Reynard code, parts, toolbar, settings screens, or binaries are used; only its structure, integration approach, and ideas were referenced. The IPA contains no Reynard app binary, OpenIn, GeckoView binary, or libswift libraries. Resources live under `Frameworks/GeckoView.framework/Frameworks/`, the fixed path inside XUL. XUL, `lib*.dylib`, and `application.ini` are included.
- Baccus applies the iOS 15 patches (`0016` to `0018`, `0020` to `0021`) plus the remaining Baccus patches and sm-nojit to the official Mozilla 162.0 source and builds it itself. See [build-ios.md](build-ios.md) for the procedure. Launch, site display, child-process startup, and JIT reporting on a real device (iPhone 7 / iOS 15.8.2).

## Lightweight default profile

Features are not removed; defaults lean light. Custom settings and the performance options in basic settings can restore them.

- Content processes: 2 on iOS, 1 on Android/desktop (dom.ipc.processCount, webIsolated, extension)
- Pre-launched processes: disabled (dom.ipc.processPrelaunch.enabled=false)
- Fission: off by default (fission.autostart=false)
- Tab unloading: on, after 5 inactive minutes (browser.tabs.min_inactive_duration_before_unload=300000)
- Session restore: on demand
- SpiderMonkey: Baseline/Ion/Warp/Wasm on, Ion threshold 10000, GC allocation threshold 16 MB, GC high-frequency limit 256 MB, memory limit 512 MB. With JIT off, the sm-nojit layer runs (above)
- Image decode retention limit: 65536 KB, decode unit 32768 bytes
- Memory cache: 16384 KB (32768 KB on iOS), disk cache: 262144 KB, media memory cache: 16384 KB
- bfcache: 1 page, 25 history entries
- Autoplay: blocked by default (media.autoplay.default=1)
- Prefetch/prediction: off, DNS prefetch off
- Connections: max 256, 4 per server, 200 DNS cache entries
- WebRender: GPU rendering by default, software fallback setting available, minimal animation
- Telemetry and similar senders: off
- Tor: off by default

## Lightweight alternatives and original implementations

- `core/src/baccus_light.c`: arena allocator (fixed buffer, bulk reset), bounded LRU cache (max 64 entries), image decode downscale calculation (4000x3000 down to at most 1024px, decode volume from 48 MB to under 4 MB), SQLite low-memory PRAGMA generation. 
- jemalloc: 2 arenas, dirty/muzzy decay 0, background thread disabled, recorded in the mozconfigs. Replacing the allocator itself is skipped because compatibility cannot be verified.
- ICU data reduction, image decoder replacement, media codec reduction, WebRender shader simplification: skipped because compatibility cannot be verified. Reasons are in the parts table in [components.md](components.md).

## Measurements

Linux x86_64, official Firefox 162.0 build, headless, about:blank, single run (not yet re-measured on a self-built payload).

- Lightweight profile: screenshot done in 992 ms, idle RSS total 365,308 KB
- Default profile: screenshot done in 1,582 ms, idle RSS total 406,300 KB
- Includes measurement-order effects. iOS/Android devices.

SpiderMonkey-only measurements are in [components.md](components.md). Measurements with all 25 patches applied go in at integration time.

