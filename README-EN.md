<p align="center"><img src="logo.svg" alt="Baccus" width="160"></p>

# Baccus

built with meow by sqmrak, https://github.com/sqmrak/meow

[日本語](README.md)

- Version: 1.0
- Bundle ID: app.kyrokage-ame.baccus
- GitHub: https://github.com/kyrokage-ame/Baccus
- Platforms: Android, iOS, Windows, macOS, Linux

## Engines

For every target, the engine is a self-built payload from the official Mozilla Gecko 162.0 source with the 25 Baccus patches applied (including sm-nojit). Release artifacts do not keep prebuilt engines (official GeckoView AAR, official Firefox builds, or builds bundled with other projects). A target without an engine is labeled as such. Per-target patch status and measured values are in the table in [README-EN/gecko.md](README-EN/gecko.md). SpiderMonkey js shell aside, there is no engine (shell only).

| Target | Web rendering |
|---|---|
| iOS arm64 (IPA) | Absent (shell only) | Original shell (no engine) | Not applied | Not applied | IPA 4,336,066 bytes, 145 entries, app binary 7,206,832 bytes, no XUL, 0 `lib*.dylib` files, no `application.ini`, features.json 444 entries, home/welcome bundled, Info.plist app.kyrokage-ame.baccus / 1.0 / MinimumOSVersion 15.0 |
| Android arm64 (APK) | Absent (shell only) | Original shell (no engine) | Not applied | Not applied | APK 1,018,108 bytes, 219 entries, no `libxul.so`, no `omni.ja`, no `libtor.so`, `libbaccus.so` 207,336 bytes, features.json 444 entries, home/welcome bundled, signature v2/v3 verified, badging app.kyrokageame.baccus / versionCode 1 / versionName 1.0 |
| Desktop | Shell only + PC UI (Baccus extension and profile), no engine |
| Targets without an engine | Status is recorded in [README-EN/gecko.md](README-EN/gecko.md). A C-shell-only target is labeled as having no engine |

- iOS arm64 IPA: no engine (shell only). IPA 4,336,066 bytes, no XUL, 0 `lib*.dylib` files, no `application.ini`.
- No Reynard code, parts, toolbar, settings screens, or binaries are used. Only its structure, integration approach, and ideas were referenced. The Helper appex and ts_ptrace_jit are original implementations. The IPA contains no Reynard app binary, OpenIn, GeckoView binary, or libswift libraries (145 entries scanned, 0 matches).
- Gecko/Firefox is MPL-2.0. Corresponding source is the official Mozilla Firefox 162.0 source plus `patches/gecko/` in this repository. No Firefox trademark rights are granted.
- There are 25 patches (`patches/gecko/0001` to `0018` and `0020` to `0026`; `0019` does not exist). See [README-EN/components.md](README-EN/components.md) for the breakdown.
- sm-nojit is an original work by the Baccus author, made earlier and previously unpublished. The original targets Firefox ESR 153.9 (`patches/gecko/sm-nojit/original/`, unmodified); the port targets Gecko 162.0 (`patches/gecko/0022` to `0026`). They are bundled separately. See [README-EN/gecko.md](README-EN/gecko.md).
- "JIT off" sits directly under Tor in settings (Tor, then JIT off, then Tor status; off by default, applies on restart). Turning it on switches `javascript.options.disable_jit` and related prefs and runs on the sm-nojit no-JIT layer. Per-target application status is in the table in [README-EN/gecko.md](README-EN/gecko.md); every target except the SpiderMonkey js shell has no engine, so switch confirmation on a device or a real engine is unverified.

## Common behavior

- "My" (a circled-M letter icon), fixed at the very bottom of the sidebar, initially holds 100 items: Tor plus all 99 web actions (same on iOS, Android, and desktop). It can be edited from settings and from "Myを編集" (edit My) at the bottom of My; actions, the tab list, sidebar sections, sites, and RSS feeds can be added, removed, and reordered. iOS items whose execution path differs are recorded in [README-EN/ui.md](README-EN/ui.md).
- The toolbar pinned button initially holds an RSS button (NHK News). Settings can hide it or pin an action (including My), a site, or an RSS feed, with editable name and URL.
- Home page widgets start empty. Settings > Home page adds, reorders, and removes site/RSS/news widgets and sets item count and size. The top of the home page is the transparent logo only, with no edit button (same on PC). "Home page wallpaper" at the top of Settings > Home page sets photo choice, wallpaper on/off, overlay (0-80), blur (0-24), brightness (-50 to 50), and wallpaper deletion, with identical placement and wording on all platforms, sharing the photo and adjustment values with the theme photo.
- The tab list shows home as "Home Page" with the white-background app icon as its favicon and `home://page` as its detail. The address field is empty on home, and typing `home://page` in the address field returns to the home page.
- On a site, the address field shows only the domain until tapped; tapping shows the full URL, fully selected.
- Besides the 24 themes, a photo theme uses a chosen photo (overlay, blur, and brightness adjustments). The default app icon is white, selectable independently of the theme.
- The PC UI is white-based, with the same blue accent `#0060df` as the mobile white/system themes on frames, the selected tab, the address bar, buttons, the sidebar, and settings. A chosen theme or style accent takes precedence. The PC top bar is the mobile bar stretched wide (sidebar, back, forward, reload, address field, pinned buttons, new tab, progress inside the bar), and the sidebar uses the mobile left rail (items plus My at the bottom) with a content pane and a horizontal-bar tab list.
- Search engines: 18 built in plus a custom URL, 19 choices in total. The custom entry is a URL template (`%s` supported).
- The About section in settings holds "About Baccus" and "GitHub" side by side. "About Baccus" reopens the Welcome page; "GitHub" opens https://github.com/kyrokage-ame/Baccus inside the app.
- Extensions install automatically after download or file selection, enablement is verified, and they appear in the list. Tapping a list row opens its settings page. The store entry in settings is labeled only "Firefox". See [README-EN/extensions.md](README-EN/extensions.md) for details and platform differences.
- Tor is off by default. See [README-EN/tor.md](README-EN/tor.md) for status display and routing differences.
- `ftp://` connects with a built-in client through listing and download (Android and iOS). Real-server connections are unverified. See [README-EN/pdf-schemes-dns.md](README-EN/pdf-schemes-dns.md).

## sm-nojit

sm-nojit is my own original work, as the author of Baccus, written earlier and previously unpublished. It is a no-JIT acceleration layer built on SpiderMonkey's Portable Baseline Interpreter; it switches to the new layer automatically where JIT is unavailable (executable-memory allocation failure, W^X, iOS, CPUs without JIT support), with `MOZ_JS_NOJIT_TIER=1`, or with `javascript.options.disable_jit=true`. Otherwise the normal JIT runs. It does not reach JIT speed; where JIT is available, the normal JIT is faster.

The original targets Firefox ESR 153.9 (`patches/gecko/sm-nojit/original/`, unmodified); the port targets Gecko 162.0 (`patches/gecko/0022` to `0026`). They are bundled separately.

Measurements (Linux x86_64, SpiderMonkey alone, 8 micro and 8 Octane-style benchmarks, best of 5 runs, load average 1 to 5 during measurement, so read the ratios): the new layer is 1.63x geometric mean on micro and 1.85x on Octane-style benchmarks versus the stock interpreter. Versus blinterp it is 0.79x on micro (slower) and 1.19x on Octane-style. Versus baseline JIT it is 0.88x on Octane-style, and 0.21x versus full JIT. Speed on real devices is unverified.

Known failures: the original has 18 jit-tests failures and 453 lines of jsapi-tests failures. Re-run on the 162.0 port, jsapi-tests has 455 failures (all segfaults; 438 JIT ABI tests and 17 others, the 17 matching the original, with no new kind of failure), and jit-tests is PASS 14551 / FAIL 24 (the original failures all reproduce except one deleted file; the 7 new ones are 3 memory kills and 4 JIT-assumption assertions).

Porting and reuse (patch application, mozconfigs, bench/test scripts, porting to other versions) is documented in [README-EN/sm-nojit.md](README-EN/sm-nojit.md).

## License

- Baccus original code (`core/`, `ui/`, `platform/`, `extensions/`, `profile/`, `scripts/`, etc.) and sm-nojit are MPL-2.0. Full text: [LICENSE](LICENSE).
- Gecko/SpiderMonkey/Firefox is MPL-2.0 and is not included in this repository. Fetching the official source and applying the patches in `patches/gecko/` does not change the license of the fetched source or of the files the patches modify; it stays MPL-2.0. Files inside the Gecko tree under other licenses keep their own notices. No Firefox trademark rights are granted.
- Tor is BSD 3-Clause (Tor.framework on iOS is MIT; its dependencies OpenSSL is Apache-2.0, libevent and zstd are BSD 3-Clause, liblzma is public domain). meow is a build tool, credited in the line at the top. Octane is a fetched benchmark, not bundled, BSD 3-Clause. The icon and logo are artwork by the Baccus author, MPL-2.0. The per-file breakdown is in [NOTICE](NOTICE).
- Obtaining source for binaries: a binary containing Gecko is built from the official Mozilla Firefox 162.0 source (https://github.com/mozilla-firefox/firefox, ref `FIREFOX_162_0_RELEASE`, or firefox-162.0.source.tar.xz) with the patches in `patches/gecko/` applied in order (`scripts/apply-gecko-patches.sh`), combined with the Baccus source. The Baccus source and the full patch set are available at https://github.com/kyrokage-ame/Baccus and in `Baccus-v1.0-source.tar.xz`. Per-target engine status and versions are recorded in [README-EN/gecko.md](README-EN/gecko.md) and the shipped MANIFEST.

## Details

- [iOS build](README-EN/build-ios.md)
- [Android build](README-EN/build-android.md)
- [Desktop and all binaries](README-EN/build-desktop.md)
- [Core](README-EN/core.md)
- [UI](README-EN/ui.md)
- [Extensions](README-EN/extensions.md)
- [Gecko](README-EN/gecko.md)
- [sm-nojit](README-EN/sm-nojit.md)
- [License](NOTICE) ([LICENSE](LICENSE))
- [Tor](README-EN/tor.md)
- [444 features](README-EN/features.md)
- [Release and verification](README-EN/release.md)
- [PDF, special schemes, DNS](README-EN/pdf-schemes-dns.md)
- [Internal components and performance](README-EN/components.md)
- [Feature list](FEATURES.md)

## Structure

- `core/` C11. Feature registry, settings, tabs, history, URL handling, gesture classification, page injection, extension registry, WebExtension host, store detection, Tor control data.
- `ui/` C11. Layout calculation, draw command generation, settings filtering.
- `extensions/` Extension framework, themes, examples, feature packs.
- `platform/ios/` Objective-C. Original shell (no engine).
- `platform/android/` Java, GeckoView 162.0, JNI.
- `platform/desktop/` C shell.
- `profile/` Desktop profile and the Baccus extension XPI.
- `patches/gecko/` 25 patches for Gecko 162.0 plus sm-nojit (original and port are distinguished in `patches/gecko/sm-nojit/README.md`).
- `scripts/` Generation, fetch, build, and verification scripts.
- `meow.toml` iOS build definition.

## Basic build

```sh
python3 scripts/generate_features.py
make test
node scripts/test_store.js
sh scripts/verify-gecko-patches.sh <gecko-162.0-source-dir>
```

## Release files

- `Baccus-v1.0-arm64.ipa` arm64
- `Baccus-v1.0-arm64.apk` arm64
- `Baccus-v1.0-source.tar.xz`
- `Baccus-v1.0-binaries.tar.xz`

Sizes, sha256, and unverified items are in [README-EN/release.md](README-EN/release.md).
