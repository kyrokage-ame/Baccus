# Internal components and performance

[Top](../README-EN.md)

## State per target

For every target, the engine is a self-built payload from the official Mozilla 162.0 source with the 25 Baccus patches applied (including sm-nojit); prebuilt engines do not remain in the release. Per-target application status and measured values go into the table in [gecko.md](gecko.md) at integration time.

- SpiderMonkey (js shell, Linux x86_64): has built from source (measurements below are from when there were 15 patches). With all 25 patches applied the js shell is 39,334,016 bytes; the new layer is 1.63x geometric mean on micro benchmarks and 1.85x on Octane-style benchmarks vs cpp-interp.
- iOS arm64: original shell, no engine ([gecko.md](gecko.md)). Lightening is done through patches and prefs (2 content processes, tab unloading, cache limits) plus background-tab unloading, lite mode, and tab freezing. Unverified on a device.
- Android arm64: no engine (shell only). APK 1,018,108 bytes, no `libxul.so`, `omni.ja`, or `libtor.so`.
- Desktop: no engine (shell only plus PC UI, including the lightweight profile). Per-target status is recorded in [gecko.md](gecko.md).
- Linux Firefox: status goes into the table in [gecko.md](gecko.md) at integration time.

## 25 patches (patches/gecko/)

25 patches, `0001` to `0018` and `0020` to `0026` (`0019` does not exist). Whether all 25 apply in order to a pristine 162.0 tree, and whether each target builds, is checked at integration time and recorded in [gecko.md](gecko.md).

- `0001` to `0015`: telemetry, discovery, shield, normandy, getAddons cache and system add-on updates off; per-target mozconfigs (Linux/js: -O2 + thin LTO; Android/iOS: -Os + cross LTO; strip; crashreporter/updater/tests/debug off); SpiderMonkey JIT/GC thresholds; process counts; cache caps; jemalloc; SQLite; fonts; network; extension signature requirement off; Tor defaults
  - SpiderMonkey JIT: baseline threshold 100 to 50, Ion 1500 to 3000, trial-inlining 500 to 1000, baseline queue 8 to 4, Ion script limit 100k to 50k bytecode, wasm Ion batch 1100 to 700
  - SpiderMonkey GC: nursery cap 64MB to 16MB, allocation threshold 27 to 16MB, malloc threshold 38 to 24MB, heap growth 150 to 130, GC helper threads 8 to 2, mem.max 1024MB
  - Processes: processCount 8 to 2, webIsolated 4 to 2, prelaunch 3 to 1, sessionhistory viewers 2, entries 25
  - Cache caps: memory 32MB, disk 128MB, media 64MB, media memory total 128MB, image surfacecache about 2GB to 64MB, image.cache 20MB to 8MB
  - jemalloc chunk reuse cap 128MiB to 16MiB, SQLite page cache 2MiB to 512KiB, font word cache 10000 to 4000
  - Network: max connections 900 to 256, per-server 6 to 4, speculative connections 20 to 6, DNS cache 800 entries/120s, prefetch off
  - Extensions: signature requirement off, autoDisableScopes 0 (for store/file direct install)
  - Tor defaults: socks_remote_dns on, .onion blocking off (proxy stays off until toggled)
- `0016` to `0018`, `0020` to `0021`: iOS 15 support (deployment target, child processes, JIT, toolchain, libc++)
- `0022` to `0026`: the sm-nojit port to 162.0. sm-nojit is an original work by the Baccus author, made earlier and previously unpublished; the original (for Firefox ESR 153.9, `patches/gecko/sm-nojit/original/`, unmodified) and the port are bundled separately. See [gecko.md](gecko.md) and `patches/gecko/sm-nojit/README.md`. "JIT off" directly under Tor in settings (off by default, applies on restart) switches to the new no-JIT layer.

## Measurements (SpiderMonkey alone)

Measured on source with 15 patches applied (measurements with 25 patches go in at integration time).

- js shell stripped: 39,103,592 bytes. Startup 24-26ms, max RSS 18-19MB.
- Benchmark total 276-299ms, max RSS 70MB. Nursery cap 64MB vs 16MB: no speed difference (wall 282-291ms vs 285-289ms).
- Existing whole-browser measurement (Linux, official Firefox 162.0 build plus lightweight profile): startup 992ms, memory 365MB; default 1,582ms, 406MB. Not yet re-measured on a self-built payload.
- Patch effects on browser startup, scrolling, and page rendering, and JIT-off speed/memory, are recorded at integration time as measured values only. Unmeasured values are not written.

## Component table

| Component | Done | Why replacement was skipped |
|---|---|---|
| Allocator (mozjemalloc) | Chunk reuse cap 128 to 16MiB | Cannot replace (used everywhere). MALLOC_CONF has no effect |
| Strings/hash/vectors (mfbt etc.) | No change | Cannot replace (ABI, used everywhere, already optimized) |
| Image decoders (libpng/libjpeg-turbo/libwebp/AVIF/GIF/JXL) | Cache caps, decode chunk size | Current versions with SIMD. Replacement breaks compatibility and security updates |
| Media codecs/audio (ffvpx/libvpx/opus/vorbis/cubeb) | Media cache caps | Replacement skipped |
| Font shaping (harfbuzz/graphite2/cairo/skia) | Word cache cap, shorter font loader delay | Replacement skipped |
| ICU | No change | Data already reduced. Cutting locales breaks Intl compatibility |
| Compression (zlib/zstd/brotli) | No change | All current. Replacement unverified, compatibility risk |
| Crypto/TLS/certificates (NSS) | No change | Cannot replace (certificate validation, compatibility) |
| SQLite | Page cache 512KiB | Replacement skipped. page_size is tied to the encrypted DB |
| Network (HTTP/2, HTTP/3) | Connection pool, speculative connections, DNS cache tuning | Cannot replace |
| Rendering (WebRender/SWGL) | GPU rendering kept as default | Cannot replace. Forcing software rendering is slower, not adopted |
| DOM/layout/style | Process count, sessionhistory caps | Hot-path rewrites carry large compatibility risk |
| Event handling | No change | Unmeasured rewrites risk making it slower |
| Startup initialization | Less prelaunch, sending/recommendation services off | Done |
| Extension host/injection | Signature requirement off, autoDisableScopes 0 | Injection path rewrite skipped for compatibility |
| SpiderMonkey GC/JIT | Thresholds, queues, caps tuned and measured | Interpreter threshold kept |
| Telemetry and sending | Unified off, empty in mozconfig | Done |

## Steps

```sh
sh scripts/fetch-gecko.sh
sh scripts/apply-gecko-patches.sh <source-dir>
sh scripts/verify-gecko-patches.sh <source-dir>
sh scripts/build-gecko.sh js
```
