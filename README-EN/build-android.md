# Android build

[Top](../README-EN.md)

## Target

- App name: Baccus
- Package: app.kyrokageame.baccus
- Version: 1.0
- versionCode: 1
- Architecture: arm64-v8a
- minSdk: 26
- targetSdk: 34
- Languages: Java, C11
- Web rendering: self-built GeckoView 162.0 (Gecko 162.0; official Mozilla 162.0 source + 25 Baccus patches + sm-nojit)
- Native libraries: `lib/arm64-v8a/libxul.so`, `libtor.so`, `libbaccus.so`, and `assets/omni.ja` are included
- Application status of the 25 patches and sm-nojit (`0022` to `0026`) goes into the table in [gecko.md](gecko.md) at integration time. The lightweight profile is applied through prefs
- Default app icon: white (`@mipmap/ic_launcher_white`, adaptive icon), selectable independently of the theme. A photo theme (photo choice, overlay, blur, brightness) is also available
- Settings: full-screen. Section order is Privacy, DNS, PDF, Performance, Basic, Extensions, Custom, Appearance, Home page, Scripts, Engine, About. About holds "About Baccus" and "GitHub" side by side
- My initially holds 100 items, Tor plus all 99 web actions, the same as iOS and desktop. The pinned button initially holds RSS (NHK News)
- Home page: widgets start empty and are edited in detail in settings. The tab list shows "Home Page" with the white-background app icon as favicon, `home://page` as detail, and an empty address field. On a site, only the domain is shown
- Search engines: 19 built in plus a custom URL, 19 engines plus a custom URL in total
- Tor: on/off in basic settings, off by default, with status display ([tor.md](tor.md)). "JIT off" sits directly under Tor (off by default, applies on restart); turning it on switches `javascript.options.disable_jit` and related prefs and the self-built GeckoView `setJavaScriptJitEnabled` path to the sm-nojit no-JIT layer. Confirmation on a real engine (Gecko 162.0 included)
- Extensions: automatic install, enablement check, list display, tap a row for its settings page. The store entry is labeled only "Firefox" ([extensions.md](extensions.md))

## Requirements

- JDK 17
- Android build-tools 34
- Android platform 34
- Android NDK
- Python 3
- No GeckoView AAR is included (Gecko 162.0 included, with Gecko 162.0)
- tor-android 0.4.9.18.1 AAR (fetched by the script)

The official GeckoView AAR is not used; the APK includes the self-built GeckoView 162.0.

## Steps

```sh
sh scripts/build_android.sh /path/to/Baccus-v1.0-android-arm64.apk
```

## What the script does

1. Fetches the GeckoView AAR and dependencies and the tor-android AAR (replaced with the self-generated AAR at integration).
2. Compiles `core/`, `ui/`, and JNI into an arm64 shared library with NDK clang.
3. Extracts classes.jar, assets, and `jni/arm64-v8a/*.so` (libxul.so etc.) from the AAR.
4. Extracts `libtor.so` and GeoIP (geoip/geoip6) from tor-android.
5. Bundles resources and assets (features.json, home, welcome, etc.) with `aapt2 compile`/`aapt2 link`.
6. Builds `classes.dex` with `javac` and `d8`.
7. Aligns with `zipalign` and signs with `apksigner`.
8. Verifies with `apksigner verify` and `aapt2 dump badging`.

