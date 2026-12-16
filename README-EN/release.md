# Release and verification

[Top](../README-EN.md)

## Engine per target

For every target, the engine is a self-built payload from the official Mozilla 162.0 source with the 25 Baccus patches applied (including sm-nojit). The table in [gecko.md](gecko.md) is authoritative for per-target status and is filled in from the artifacts at integration time.

- iOS arm64 IPA: original shell (same UI as Android, SceneDelegate launch), Gecko 162.0 included. IPA Gecko 162.0 included, XUL included, 0 `lib*.dylib` files, no `application.ini`. No Reynard code, parts, toolbar, settings screens, or binaries are included.
- Android arm64 APK: Gecko 162.0 included (with Gecko 162.0). APK Gecko 162.0 included, `libxul.so` included, `omni.ja`, or `libtor.so`; `libbaccus.so` 207,336 bytes.
- Desktop: Gecko 162.0 with PC UI. The PC UI lives in desktop-ui/ (profile, autoconfig, run-baccus.sh/.bat/.command, Baccus-v1.0-desktop.xpi 388,216 bytes) and applies to Windows, macOS, Linux in all package formats, and Phosh. PocketMarketOS uses the mobile UI as-is.
- iOS arm / arm64e: C with Gecko 162.0. No engine.
- SpiderMonkey js shell (Linux x86_64): source build with the 25 patches applied to the Gecko 162.0 source. 39,334,016 bytes; new layer 1.63x geometric mean on micro benchmarks and 1.85x on Octane-style benchmarks vs cpp-interp.
- sm-nojit is an original work by the Baccus author, made earlier and previously unpublished. The original (for ESR 153.9) and the 162.0 port (`0022` to `0026`) are bundled separately in the source. Per-target application status is recorded in [gecko.md](gecko.md).

## Packaging

```sh
sh scripts/package-linux.sh
sh scripts/build_binaries.sh package
sh scripts/build_binaries.sh verify
xz -t Baccus-v1.0-source.tar.xz
xz -t Baccus-v1.0-binaries.tar.xz
tar -tJf Baccus-v1.0-source.tar.xz
tar -tJf Baccus-v1.0-binaries.tar.xz
```

## Contents

- 444 features, 44 genres, 44 packs, 24 theme extensions, 100 initial My items (Tor plus 99 web actions)
- Zero broken README links
- IPA contents: arm64, Info.plist (bundle ID app.kyrokage-ame.baccus, version 1.0, MinimumOSVersion 15.0), features.json with 444 entries, home/welcome bundled, XUL included, lib*.dylib, or application.ini (Gecko 162.0 included), no Reynard app binary, OpenIn, GeckoView binary, or libswift libraries. Gecko 162.0, app binary 7,206,832 bytes
- APK: signature v2/v3 verified, badging app.kyrokageame.baccus / versionCode 1 / versionName 1.0, arm64 libraries are libxul.so, libtor.so, and libbaccus.so. features.json 444 entries, home/welcome bundled
- `xz -t` on both tar.xz files and no other project's app parts inside (names containing reynard, .tipa files, old IPAs, another project's app binary)
- Each target's engine payload, provenance, and 25-patch and sm-nojit status match between the MANIFEST and [gecko.md](gecko.md)

## Current specification (summary)

- White base, compact, one-line bar (no shadow, no placeholder, no blue circle), unified across platforms. The sidebar has no logo, app name, or version; items are selectable in settings. Web actions live in "My" at the very bottom of the sidebar with 100 initial items (Tor plus 99), and the toolbar holds a pinned button (initially RSS). Settings are full-screen. My items work the same way on every platform.
- "JIT off" sits directly under Tor in the Privacy section of settings (off by default, applies on restart).
- Home page widgets start empty and are edited in detail in settings. The top of home is the transparent logo only. The tab list shows "Home Page" with the white-background app icon as favicon, `home://page` as detail, and an empty address field. On a site, the address field shows only the domain.
- The tab list is a wide-bar list: real favicons, thick border on the current tab, swipe right-to-left to delete, left-to-right to stop background activity, "New tab" at the bottom.
- 8 style presets (floating, flat, compact, bottombar, topbar, orion, firefox, cake) plus fine adjustments. 24 theme extensions and a photo theme. The default app icon is white, selectable independently of the theme.
- The Welcome page is a 4-page horizontal swipe flow ending in "始める！" (start), which opens home. It shows on first launch only and can be reopened from Settings > About > "About Baccus". "GitHub" sits beside it in About and opens inside the app.
- Search engines: 19 built in plus a custom URL.
- Extensions install automatically, enablement is verified, and they appear in the list; tapping a row opens its settings page. The store entry is labeled only "Firefox", and "Baccusに追加" (add to Baccus) covers the Firefox, Chrome, Opera, and Safari stores plus file install. Details are in [extensions.md](extensions.md).
- Tor status display and routing are in [tor.md](tor.md). iOS shows only connected / not connected, and with Tor on, page traffic, DNS, and .onion go through Tor via Gecko proxy settings .
- `ftp://` connects with a built-in client through listing and download on Android and iOS. Real-server connections ([pdf-schemes-dns.md](pdf-schemes-dns.md)).

