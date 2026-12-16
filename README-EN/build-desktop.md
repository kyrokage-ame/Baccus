# Desktop and all binaries

[Top](../README-EN.md)

## Desktop structure

- Engine: self-built Gecko 162.0 (official Mozilla 162.0 source + 25 Baccus patches + sm-nojit). The lightweight profile is applied through defaults/pref and profile/user.js. Per-target application status and measured values go into the table in [gecko.md](gecko.md) at integration time.
- Official Firefox builds are not used in the release. Every target includes the self-built Gecko 162.0 payload ([gecko.md](gecko.md)).
- Baccus extension: `profile/extensions/baccus@kyrokage-ame.xpi`. It provides settings, the 444 features, themes, styles, icons, user scripts, the sidebar, My (100 initial items), and pinned buttons.
- Unsigned extensions are not installed permanently, so the Baccus extension is reinstalled on every launch through autoconfig (baccus.cfg). With Gecko 162.0 included (with Gecko 162.0) this.
- Extension popups and settings pages use Gecko's standard display. Adding an extension from a file goes through about:addons. The store entry in settings is labeled only "Firefox".
- Tor: the official Tor Project expert bundle 16.0.4 (Tor 0.4.9.18) is bundled per target. Pluggable transports are bundled, with bridge and direct connections supported. "JIT off" sits directly under Tor (off by default, applies on restart).
- Home page (tab list shows "Home Page", detail `home://page`, empty address field), address display, 19 search engines plus a custom URL, About/GitHub placement, and the photo theme match the mobile versions ([../README-EN.md](../README-EN.md), [ui.md](ui.md)).

## C shell

`platform/desktop/main.c` is a C program using `core/` and `ui/`; it runs together with the Gecko 162.0 engine payload.

```sh
./build/baccus --version
./build/baccus --features
./build/baccus --genres
./build/baccus --layout 375 667
./build/baccus --normalize example.com
```

## Make / CMake

```sh
cmake -S . -B build -DCMAKE_BUILD_TYPE=Release
cmake --build build --config Release
```

## Packaging all binaries

```sh
sh scripts/build_binaries.sh package
```

`package` generates MANIFEST.txt from the staging `binaries/` tree and stops if another project's app parts remain (names containing reynard, .tipa files, or an IPA containing another project's app binary, OpenIn, the GeckoView binary, or libswift libraries). The iOS engine payload (XUL, lib*.dylib, Gecko resources) is included. It then creates `Baccus-v1.0-source.tar.xz` and `Baccus-v1.0-binaries.tar.xz` and verifies them with `xz -t`. The source archive excludes `build/`, `.build/`, `.git/`, `__pycache__`, and similar. The MANIFEST records each target's engine payload, provenance, patch status, and sm-nojit status; every entry is recorded.

Rebuilding the shell binaries themselves (needs zig, the NDK, Theos clang, etc.):

```sh
sh scripts/build_binaries.sh shell
```

## Targets

The table in [gecko.md](gecko.md) is authoritative for each target's engine payload and status. It is filled in from the artifacts at integration time.

- Android: arm64 (APK, Gecko 162.0 included, with Gecko 162.0); arm, x86, x86_64 (C with Gecko 162.0, Gecko 162.0 included)
- iOS: arm64 (IPA, original shell, Gecko 162.0 included); arm and arm64e (C with Gecko 162.0, Gecko 162.0 included)
- Windows: x86-64, x86, arm64 (with Gecko 162.0 plus PC UI, Gecko 162.0 included)
- macOS: arm64, x86-64 (with Gecko 162.0 plus PC UI, Gecko 162.0 included)
- Linux: x86-64, arm64, x86, arm, riscv64, loongarch64 (with Gecko 162.0 plus PC UI, Gecko 162.0 included)

There are 17 C shell binaries in total (excluding the icon PNG).

