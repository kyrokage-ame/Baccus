# Release and verification

[Top](../README-EN.md)

## Release files

| File | Size | sha256 |
|---|---|---|
| `Baccus-v1.0-arm64.ipa` | 4,336,066 bytes | `43797902aebb5064fca347b515328036d2cd8ecf43557dcb6d93ed98f444fd35` |
| `Baccus-v1.0-arm64.apk` | 1,018,108 bytes | `f1e6b137585c23a8249978dfac305d10aa975e4b4dd98db118fdda9e52c7c871` |
| `Baccus-v1.0-source.tar.xz` | 4,895,976 bytes | `acf97f3210318e3bca33c4dce72f1f70a44a19297f9e08fbbe8c270d9a4b46be` |
| `Baccus-v1.0-binaries.tar.xz` | 16,041,384 bytes | `cc1e2f6790976b38d144088275cde34d0327dffb3adcee072e1ef13a9710a8d8` |
| `Baccus-v1.0-linux-packages.zip` | 44,686,278 bytes | `8d4d7ccd0a0c21c7306b0ce42ed84f8bf9c291416fbb5ee86c7d2daf6e473bda` |

Names follow `Baccus-v1.0-<architecture>.<extension>`. Source and all binaries are tar.xz. The binaries breakdown is in `binaries/MANIFEST.txt` inside the archive. The MANIFEST records each target's engine payload, provenance, patch status, and sm-nojit status; it does not ship with entries unrecorded.

## Engine per target

For every target, the engine is a self-built payload from the official Mozilla 162.0 source with the 25 Baccus patches applied (including sm-nojit). The table in [gecko.md](gecko.md) is authoritative for per-target status and is filled in from the artifacts at integration time.

- iOS arm64 IPA: original shell (same UI as Android, SceneDelegate launch), no engine. IPA 4,336,066 bytes, no XUL, 0 `lib*.dylib` files, no `application.ini`. No Reynard code, parts, toolbar, settings screens, or binaries are included.
- Android arm64 APK: no engine (shell only). APK 1,018,108 bytes, no `libxul.so`, `omni.ja`, or `libtor.so`; `libbaccus.so` 207,336 bytes.
- Desktop: targets with a self-built Gecko 162.0 payload and targets without an engine are recorded in the table in [gecko.md](gecko.md). The Baccus extension is reinstalled on every launch through autoconfig.
- iOS arm / arm64e: C shell only. No engine.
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

## Verification items

- 444 features, 44 genres, 44 packs, 24 theme extensions, 100 initial My items (Tor plus 99 web actions)
- Zero broken README links
- IPA contents: arm64, Info.plist (bundle ID app.kyrokage-ame.baccus, version 1.0, MinimumOSVersion 15.0), features.json with 444 entries, home/welcome bundled, no XUL, lib*.dylib, or application.ini (no engine), no Reynard app binary, OpenIn, GeckoView binary, or libswift libraries. 145 entries, app binary 7,206,832 bytes
- APK: signature v2/v3 verified, badging app.kyrokageame.baccus / versionCode 1 / versionName 1.0, only arm64 library is libbaccus.so 207,336 bytes (no libxul.so or libtor.so). 219 entries, features.json 444 entries, home/welcome bundled
- `xz -t` on both tar.xz files and no other project's app parts inside (names containing reynard, .tipa files, old IPAs, another project's app binary)
- Sizes and sha256 (table above, as stated above)
- Each target's engine payload, provenance, and 25-patch and sm-nojit status match between the MANIFEST and [gecko.md](gecko.md)

## Current specification (summary)

- White base, compact, one-line bar (no shadow, no placeholder, no blue circle), unified across platforms. The sidebar has no logo, app name, or version; items are selectable in settings. Web actions live in "My" at the very bottom of the sidebar with 100 initial items (Tor plus 99), and the toolbar holds a pinned button (initially RSS). Settings are full-screen. iOS My items with a different execution path are recorded in [ui.md](ui.md).
- "JIT off" sits directly under Tor in the Privacy section of settings (off by default, applies on restart).
- Home page widgets start empty and are edited in detail in settings. The top of home is the transparent logo only. The tab list shows "Home Page" with the white-background app icon as favicon, `home://page` as detail, and an empty address field. On a site, the address field shows only the domain.
- The tab list is a wide-bar list: real favicons, thick border on the current tab, swipe right-to-left to delete, left-to-right to stop background activity, "New tab" at the bottom.
- 8 style presets (floating, flat, compact, bottombar, topbar, orion, firefox, cake) plus fine adjustments. 24 theme extensions and a photo theme. The default app icon is white, selectable independently of the theme.
- The Welcome page is a 4-page horizontal swipe flow ending in "始める！" (start), which opens home. It shows on first launch only and can be reopened from Settings > About > "About Baccus". "GitHub" sits beside it in About and opens inside the app.
- Search engines: 18 built in plus a custom URL, 19 choices in total.
- Extensions install automatically, enablement is verified, and they appear in the list; tapping a row opens its settings page. The store entry is labeled only "Firefox", and "Baccusに追加" (add to Baccus) covers the Firefox, Chrome, Opera, and Safari stores plus file install. Platform differences are in [extensions.md](extensions.md).
- Tor status display and routing are in [tor.md](tor.md). iOS shows only connected / not connected, and with Tor on, page traffic, DNS, and .onion go through Tor via Gecko proxy settings (real connections unverified).
- `ftp://` connects with a built-in client through listing and download on Android and iOS. Real-server connections are unverified ([pdf-schemes-dns.md](pdf-schemes-dns.md)).

## Unverified

- Launch and operation on a real iOS device (iPhone 7), TrollStore installation
- Launch and operation on a real Android device
- Real downloads from the extension store, automatic install, enablement, AdGuard effectiveness
- Real Tor connections, .onion reachability
- Real RSS/news fetching, PDF display/saving, FTP/Gopher real connections, DNS switching effectiveness
- Completion of each target's self-build, 25-patch and sm-nojit application status, JIT-off switching effectiveness (as stated above)
- GUI launch on Windows/macOS
