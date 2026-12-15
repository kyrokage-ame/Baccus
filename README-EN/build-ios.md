# iOS build

[Top](../README-EN.md)

## Target

- App name: Baccus
- Bundle ID: app.kyrokage-ame.baccus
- Version: 1.0
- Architecture: arm64
- Minimum iOS: 15.0 (`meow.toml`, Info.plist MinimumOSVersion)
- Web rendering: self-built Gecko 162.0 engine payload (direct XUL)
- Shell: `platform/ios/Shell.m` + `platform/ios/BCGeckoBackend.m` (Objective-C/UIKit, original implementation, same UI as Android, SceneDelegate launch). The official Objective-C/C API (`MainProcessInit`/`ChildProcessInit`/`GeckoViewOpenWindow`) is called via dlopen+dlsym
- No engine (shell only). IPA 4,336,066 bytes, 145 entries, app binary 7,206,832 bytes, no `Frameworks/XUL`, 0 `lib*.dylib` files, no `application.ini`.
- No Reynard code, parts, toolbar, settings screens, or binaries are used; only its structure, integration approach, and ideas were referenced. Absence of the Reynard app binary, OpenIn, the GeckoView binary, and libswift libraries in the IPA is checked at integration time. The Helper appex (`PlugIns/Baccus Helper.appex`) and `ts_ptrace_jit` are original implementations
- Tor: a Tor static library is linked in. Turning it on starts SOCKS5 on 127.0.0.1:9050 and routes page traffic, DNS, and .onion through Tor via Gecko proxy settings ([tor.md](tor.md); real connections unverified)
- "JIT off" sits directly under Tor in the Privacy section of settings (off by default, applies on restart). Turning it on switches `javascript.options.disable_jit` and related prefs and runs on the sm-nojit no-JIT layer. Confirmation on a real engine is unverified (no engine)
- My initially holds 100 items, Tor plus all 99 web actions, the same as Android and desktop. iOS items with a different execution path are recorded in [ui.md](ui.md)
- Default app icon: white (Info.plist CFBundlePrimaryIcon is AppIconWhite). Alternate icons: Black, Blue, Dark, Mono

## Steps

Building the engine payload needs: the official Mozilla Firefox 162.0 source, Rust (aarch64-apple-ios target), Theos clang, iPhoneOS15.6.sdk, wasi-sdk, and ldid. The mozconfig is `build/mozconfig.baccus-ios`; the SDK overlay is `build/ios-sdk-overlay/`.

```sh
sh scripts/build-gecko-ios.sh
```

`scripts/build-gecko-ios.sh` applies `patches/gecko/*.patch` (25 patches) to the 162.0 source and builds with `build/mozconfig.baccus-ios`. There is no engine output artifact (shell only).

Creating the IPA needs: meow, Theos clang, iPhoneOS15.6.sdk, ldid, the Tor static library (`platform/ios/tor/tor.a`, or `BACCUS_TOR_A`), and the self-built Gecko 162.0 engine payload (extracted directory via `BACCUS_IOS_ENGINE`).

```sh
sh scripts/build_ios.sh /path/to/Baccus-v1.0-arm64.ipa
```

`scripts/build_ios.sh` builds `platform/ios/*.m` and `platform/ios/gecko/BCGecko.m` per `meow.toml`, bundles the engine payload (XUL, lib*.dylib, Gecko resources) with the original Helper appex and `ts_ptrace_jit`, signs with ldid, and creates the IPA. At integration, record that the engine payload is the self-built output (not a build bundled with another project) and fill in the fields in [gecko.md](gecko.md) and [release.md](release.md).

## Entitlements

The app is signed with `platform/ios/gecko/entitlements.plist` (`platform/ios/entitlements.plist` has the same content). Main entries:

- `application-identifier`: app.kyrokage-ame.baccus
- `com.apple.private.security.no-sandbox`, `platform-application`: true
- `dynamic-codesigning`, `get-task-allow`: true
- `com.apple.developer.kernel.increased-memory-limit`, `com.apple.developer.kernel.extended-virtual-addressing`: true
- `com.apple.private.memorystatus`, `com.apple.private.persona-mgmt`: true
- `com.apple.developer.web-browser`: true
- AppDataContainers/MobileDocuments, iokit-user-client-class, mach-lookup exceptions

The Helper appex and `ts_ptrace_jit` are signed with `platform/ios/gecko/Helper/entitlements.plist` and `platform/ios/gecko/ts_ptrace_jit.entitlements.plist` respectively. TrollStore is assumed.

## Verification

```sh
unzip -t Baccus-v1.0-arm64.ipa
unzip -l Baccus-v1.0-arm64.ipa
```

Checks: `Payload/Baccus.app/Baccus` is arm64, Info.plist bundle ID and version 1.0, entitlements, features.json has 444 entries, home/welcome bundled, no `Frameworks/XUL`, `lib*.dylib`, or `application.ini` (no engine), and no Reynard app binary, OpenIn, GeckoView binary, libswift libraries, or reynard-named files. Measured values: IPA 4,336,066 bytes, 145 entries, features.json 444 entries, home/welcome bundled.

## License

- Tor: notices bundled in the in-app `TorNotice.txt`.
- Gecko/Firefox: MPL-2.0. Corresponding source is the official Mozilla Firefox 162.0 source plus `patches/gecko/` in this repository (including the sm-nojit original and port). No Firefox trademark rights are granted.

## Unverified

- Launch, site display, scrolling, and tab/sidebar operation on a real iPhone 7 are unverified, as are child-process startup and JIT reporting.
- Installation via TrollStore is unverified.
- Real downloads from the extension store, automatic install, enablement, and AdGuard-style filter effectiveness are unverified.
- Real Tor connections are unverified.
