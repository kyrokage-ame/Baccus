#!/bin/sh
set -e
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PARENT="$(cd "$ROOT/.." && pwd)"
TOOLS="${BACCUS_TOOLS:-$HOME/workspace/tools}"
ZIG="$TOOLS/zig/zig"
VERSION="1.0"
STAGING="${BACCUS_STAGING_DIR:-$PARENT/staging/binaries}"
SRC_STAGE="${BACCUS_SRC_STAGE_DIR:-$PARENT/staging-src}"
RELEASE="${BACCUS_RELEASE_DIR:-$PARENT/release}"
SRC="core/src/baccus_core.c core/src/features_table.c core/src/baccus_ext.c core/src/baccus_light.c core/src/baccus_log.c ui/src/baccus_ui.c platform/desktop/main.c"
MODE="${1:-shell}"
case "$MODE" in
    shell|manifest|package|all|verify) ;;
    -*) echo "usage: sh scripts/build_binaries.sh [shell|manifest|package|all|verify]" >&2; exit 1 ;;
    *) MODE="shell"; OUTDIR="$1" ;;
esac
SHELL_FILES="Baccus-v$VERSION-android-arm Baccus-v$VERSION-android-arm64 Baccus-v$VERSION-android-x86 Baccus-v$VERSION-ios-arm Baccus-v$VERSION-ios-arm64 Baccus-v$VERSION-ios-arm64e Baccus-v$VERSION-linux-arm Baccus-v$VERSION-linux-arm64 Baccus-v$VERSION-linux-loongarch64 Baccus-v$VERSION-linux-riscv64 Baccus-v$VERSION-linux-x86 Baccus-v$VERSION-linux-x86-64 Baccus-v$VERSION-macos-arm64 Baccus-v$VERSION-macos-x86-64 Baccus-v$VERSION-windows-arm64.exe Baccus-v$VERSION-windows-x86-64.exe Baccus-v$VERSION-windows-x86.exe Baccus-v$VERSION-icon.png"
die() {
    echo "error: $1" >&2
    exit 1
}
need() {
    [ -e "$1" ] || die "missing: $1"
}
check_features() {
    EXPECTED="${BACCUS_FEATURES_EXPECTED:-444}"
    COUNT="$(python3 -c 'import json,sys; print(len(json.load(open(sys.argv[1]))))' "$ROOT/generated/features.json")"
    echo "features: $COUNT"
    [ "$COUNT" = "$EXPECTED" ] || die "features $COUNT != $EXPECTED"
}
build_shell() {
    OUTDIR="${OUTDIR:-$STAGING/shell}"
    cd "$ROOT"
    if [ "$BACCUS_REGEN_FEATURES" = "1" ]; then
        python3 scripts/generate_features.py
    fi
    check_features
    need "$ZIG"
    need "$TOOLS/theos/toolchain/linux/iphone/bin/clang"
    need "$TOOLS/theos/sdks/iPhoneOS15.6.sdk"
    need "$TOOLS/meow-tools/.toolchain.tmp/linux/iphone/bin/clang"
    need "platform/desktop/icon.png"
    for f in $SRC; do need "$f"; done
    mkdir -p "$OUTDIR"
    for n in $SHELL_FILES; do
        rm -f "$OUTDIR/$n"
    done
    build_zig() {
        name="$1"
        target="$2"
        ext="$3"
        echo "build Baccus-v$VERSION-$name$ext $target"
        case "$target" in
            *android*|*windows*|*macos*|*ios*) "$ZIG" cc -target "$target" -O2 -s -std=c11 -Icore/include -Iui/include $SRC -o "$OUTDIR/Baccus-v$VERSION-$name$ext" ;;
            *) "$ZIG" cc -target "$target" -O2 -s -std=c11 -Icore/include -Iui/include $SRC -o "$OUTDIR/Baccus-v$VERSION-$name$ext" -lm ;;
        esac
    }
    NDK_BIN="$TOOLS/ndk/toolchains/llvm/prebuilt/linux-x86_64/bin"
    if [ -x "$NDK_BIN/aarch64-linux-android26-clang" ]; then
        echo "build Baccus-v$VERSION-android-arm64"
        "$NDK_BIN/aarch64-linux-android26-clang" -O2 -std=c11 -Icore/include -Iui/include $SRC -o "$OUTDIR/Baccus-v$VERSION-android-arm64" -lm
        echo "build Baccus-v$VERSION-android-x86"
        "$NDK_BIN/i686-linux-android26-clang" -O2 -std=c11 -Icore/include -Iui/include $SRC -o "$OUTDIR/Baccus-v$VERSION-android-x86" -lm
        echo "build Baccus-v$VERSION-android-arm"
        "$NDK_BIN/armv7a-linux-androideabi26-clang" -O2 -std=c11 -Icore/include -Iui/include $SRC -o "$OUTDIR/Baccus-v$VERSION-android-arm" -lm
    else
        echo "warning: android NDK not found, android shell binaries not rebuilt: $NDK_BIN" >&2
    fi
    build_zig windows-x86-64 x86_64-windows-gnu ".exe"
    build_zig windows-x86 x86-windows-gnu ".exe"
    build_zig windows-arm64 aarch64-windows-gnu ".exe"
    build_zig macos-arm64 aarch64-macos.11.0-none ""
    build_zig macos-x86-64 x86_64-macos.10.15-none ""
    build_zig linux-x86-64 x86_64-linux-gnu ""
    build_zig linux-arm64 aarch64-linux-gnu ""
    build_zig linux-x86 x86-linux-gnu ""
    build_zig linux-arm arm-linux-gnueabihf ""
    build_zig linux-riscv64 riscv64-linux-gnu ""
    build_zig linux-loongarch64 loongarch64-linux-gnu ""
    echo "build Baccus-v$VERSION-ios-arm64"
    "$TOOLS/theos/toolchain/linux/iphone/bin/clang" -target arm64-apple-ios15.0 -isysroot "$TOOLS/theos/sdks/iPhoneOS15.6.sdk" -O2 -std=c11 -Icore/include -Iui/include $SRC -o "$OUTDIR/Baccus-v$VERSION-ios-arm64" -Wl,-platform_version,ios,15.0,15.6 -lm
    OLDTC="$TOOLS/meow-tools/.toolchain.tmp/linux/iphone/bin"
    SDK="$TOOLS/theos/sdks/iPhoneOS15.6.sdk"
    mkdir -p /tmp/baccus-oldtc
    for n in clang clang++ ld ar strip lipo; do
        ln -sf "$OLDTC/$n" "/tmp/baccus-oldtc/armv7-apple-darwin11-$n"
        ln -sf "$OLDTC/$n" "/tmp/baccus-oldtc/arm64-apple-darwin14-$n"
    done
    echo "build Baccus-v$VERSION-ios-arm armv7"
    /tmp/baccus-oldtc/armv7-apple-darwin11-clang -arch armv7 -isysroot "$SDK" \
        -miphoneos-version-min=10.0 -O2 -std=c11 -Icore/include -Iui/include $SRC \
        -o "$OUTDIR/Baccus-v$VERSION-ios-arm" -lm
    echo "build Baccus-v$VERSION-ios-arm64e arm64e"
    /tmp/baccus-oldtc/arm64-apple-darwin14-clang -arch arm64e -isysroot "$SDK" \
        -miphoneos-version-min=15.0 -O2 -std=c11 -Icore/include -Iui/include $SRC \
        -o "$OUTDIR/Baccus-v$VERSION-ios-arm64e" -lm
    rm -f "$OUTDIR"/*.pdb
    cp platform/desktop/icon.png "$OUTDIR/Baccus-v$VERSION-icon.png"
    ls -la "$OUTDIR"
}
gen_manifest() {
    need "$STAGING"
    check_features
    python3 - "$ROOT" "$STAGING" "$RELEASE" "$VERSION" <<'PY'
import glob
import hashlib
import json
import os
import subprocess
import sys
import zipfile

root, staging, release, version = sys.argv[1:5]
lines = []

def sha256(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1048576), b""):
            h.update(chunk)
    return h.hexdigest()

def describe(path, label=None):
    label = label or os.path.relpath(path, staging)
    kind = subprocess.run(["file", "-b", os.path.realpath(path)], capture_output=True, text=True).stdout.strip()
    return "%s: %d bytes, sha256 %s, %s" % (label, os.path.getsize(path), sha256(path), kind)

def zip_names(path):
    try:
        return zipfile.ZipFile(path).namelist()
    except Exception:
        return []

features = json.load(open(os.path.join(root, "generated/features.json"), encoding="utf-8"))
genres = len(set(x["category"] for x in features))
themes = len(glob.glob(os.path.join(root, "extensions/themes/*/manifest.json")))
packs = len(glob.glob(os.path.join(root, "extensions/packs/*.manifest.json")))
lines.append("Baccus v%s binaries" % version)
lines.append("features: %d, genres: %d, themes: %d, packs: %d" % (len(features), genres, themes, packs))
patches = sorted(os.path.basename(p) for p in glob.glob(os.path.join(root, "patches/gecko/*.patch")))
lines.append("gecko patches in source archive: %d (%s)" % (len(patches), ", ".join(patches) if patches else "none"))
smnojit = []
for dp, dns, fns in os.walk(os.path.join(root, "patches/gecko/sm-nojit")):
    dns[:] = [d for d in dns if d != ".git"]
    smnojit += [os.path.relpath(os.path.join(dp, f), root) for f in fns]
lines.append("sm-nojit: original work by the Baccus author (previously unpublished), bundled under patches/gecko/sm-nojit/ (%d files excluding .git); the 162.0 port and the ESR 153.9 original are kept separate there" % len(smnojit))
lines.append("patch application by target (recorded at packaging time, not inferred from file presence):")
for label, env in [("ios", "BACCUS_PATCH_STATUS_IOS"), ("android", "BACCUS_PATCH_STATUS_ANDROID"),
                   ("desktop", "BACCUS_PATCH_STATUS_DESKTOP"), ("spidermonkey", "BACCUS_PATCH_STATUS_SPIDERMONKEY")]:
    lines.append("patch status %s: %s" % (label, os.environ.get(env) or "not recorded"))
lines.append("")
lines.append("shell binaries (core/ui C shell only, no browser engine in these files):")
shell_dir = os.path.join(staging, "shell")
shell_files = sorted(glob.glob(os.path.join(shell_dir, "*"))) if os.path.isdir(shell_dir) else []
if shell_files:
    for path in shell_files:
        if os.path.isfile(path):
            lines.append(describe(path, os.path.basename(path)))
else:
    lines.append("none found in shell/")
lines.append("")
lines.append("engine payloads by target (presence checked on disk; patch application is the recorded status above):")
android_dir = os.path.join(staging, "engine/android")
aars = sorted(glob.glob(os.path.join(android_dir, "*.aar")))
apk = os.path.join(android_dir, "Baccus-v%s-arm64.apk" % version)
if not os.path.isfile(apk):
    apk = os.path.join(release, "Baccus-v%s-arm64.apk" % version)
if aars:
    for path in aars:
        lines.append("android engine: " + describe(path))
else:
    lines.append("android engine: no GeckoView AAR in engine/android/")
if os.path.isfile(apk):
    names = zip_names(apk)
    lines.append("android apk: " + describe(apk, os.path.basename(apk)))
    lines.append("android apk contents: libxul.so=%s omni.ja=%s libtor.so=%s features.json=%s home=%s welcome=%s" % (
        any(n.endswith("libxul.so") for n in names),
        any(n.endswith("omni.ja") for n in names),
        any(n.endswith("libtor.so") for n in names),
        "assets/features.json" in names,
        "assets/home/home.html" in names,
        "assets/welcome/welcome.html" in names))
else:
    lines.append("android apk: not found")
desktop_dir = os.path.join(staging, "engine/desktop")
for target in ["linux-x86_64", "linux-aarch64", "win64", "win32", "win64-aarch64", "mac"]:
    path = os.path.join(desktop_dir, target)
    if os.path.isdir(path):
        total = sum(os.path.getsize(os.path.join(dp, f)) for dp, _, fs in os.walk(path) for f in fs if os.path.isfile(os.path.join(dp, f)) and not os.path.islink(os.path.join(dp, f)))
        lines.append("desktop %s: engine payload present, %d bytes total, see engine/desktop/%s/MANIFEST.txt" % (target, total, target))
    else:
        lines.append("desktop %s: no engine payload" % target)
ios_dir = os.path.join(staging, "engine/ios")
ipa = os.path.join(ios_dir, "Baccus-v%s-arm64.ipa" % version)
if not os.path.isfile(ipa):
    ipa = os.path.join(release, "Baccus-v%s-arm64.ipa" % version)
if os.path.isfile(ipa):
    names = zip_names(ipa)
    has_xul = "Payload/Baccus.app/Frameworks/XUL" in names
    has_gv = any(n.endswith("GeckoView.framework/GeckoView") for n in names)
    has_ui_dylib = any(n.endswith("BaccusUI.dylib") for n in names)
    reynard_names = [n for n in names if "reynard" in n.lower()]
    lines.append("ios ipa: " + describe(ipa, os.path.basename(ipa)))
    xul_size = zipfile.ZipFile(ipa).getinfo("Payload/Baccus.app/Frameworks/XUL").file_size if has_xul else 0
    dylibs = [n for n in names if n.startswith("Payload/Baccus.app/Frameworks/lib") and n.endswith(".dylib")]
    app_ini = [n for n in names if n.endswith("application.ini")]
    parts = [n for n in names if "reynard" in n.lower() or "openin" in n.lower()
             or n.endswith("GeckoView.framework/GeckoView") or "libswift" in n.lower()
             or n.endswith("BaccusUI.dylib")]
    if has_xul:
        lines.append("ios engine: Gecko payload present (Frameworks/XUL=%d bytes, lib*.dylib=%d, application.ini=%s, GeckoView binary present=%s). Engine version and provenance: see application.ini in the IPA and the recorded provenance line below." % (xul_size, len(dylibs), bool(app_ini), has_gv))
    else:
        lines.append("ios engine: no Gecko payload (no Frameworks/XUL).")
    lines.append("ios reynard app parts in ipa: %d (Reynard app binary/OpenIn/GeckoView binary/libswift/BaccusUI.dylib)" % len(parts))
    lines.append("ios engine provenance: %s" % (os.environ.get("BACCUS_IOS_ENGINE_PROVENANCE") or "not recorded (set BACCUS_IOS_ENGINE_PROVENANCE at packaging time; do not ship with this line unrecorded)"))
    lines.append("ios ipa contents: entries=%d reynard-named=%d features.json=%s home=%s welcome=%s Info.plist=%s" % (
        len(names), len(reynard_names),
        "Payload/Baccus.app/features.json" in names,
        "Payload/Baccus.app/home/home.html" in names,
        "Payload/Baccus.app/welcome/welcome.html" in names,
        "Payload/Baccus.app/Info.plist" in names))
else:
    lines.append("ios ipa: not found")
if os.path.isdir(ios_dir):
    for path in sorted(glob.glob(os.path.join(ios_dir, "*"))):
        if os.path.isfile(path) and os.path.abspath(path) != os.path.abspath(ipa):
            tag = "Reynard-derived leftover" if "reynard" in os.path.basename(path).lower() or path.endswith(".tipa") else "extra file"
            lines.append("ios extra (%s): %s" % (tag, describe(path)))
js = os.path.join(staging, "engine/spidermonkey/Baccus-v%s-linux-x86_64-js" % version)
if os.path.isfile(js):
    lines.append("spidermonkey: " + describe(js))
else:
    lines.append("spidermonkey: no js shell in engine/spidermonkey/")
lines.append("")
lines.append("shell only, no engine: linux-x86, linux-arm, linux-riscv64, linux-loongarch64, android-x86, ios-arm, ios-arm64e")
lines.append("licenses: Gecko/Firefox MPL-2.0; Tor notices in the bundled Tor files and TorNotice.txt in the iOS app; iOS engine license note: %s" % (os.environ.get("BACCUS_IOS_LICENSE_NOTE") or "not recorded (set BACCUS_IOS_LICENSE_NOTE at packaging time)"))
lines.append("reynard: no Reynard code, parts, toolbar, or settings screens in this archive; iOS engine provenance is the recorded line above")
lines.append("ios tor: Tor static library linked, SOCKS5 127.0.0.1:9050 starts in-app, Gecko proxy settings route page traffic, DNS, and .onion through Tor by design; status shows connected/not-connected only; real connection not verified")
lines.append("desktop extensions: the Baccus extension is reinstalled on every launch via autoconfig; extension popups use the standard presentation, iOS shows popups/settings as full-screen pages, Android uses Gecko popups")
lines.append("ui: sidebar My, pinned buttons, no overflow (3-dot) button; specification in README/ui.md of the source archive; on-device behavior not verified")
lines.append("pc ui: desktop-ui/ (profile/user.js, profile/chrome/userChrome.css, profile/extensions/baccus@kyrokage-ame.xpi, autoconfig/, run-baccus.sh/.bat/.command, Baccus-v1.0-desktop.xpi) applies to Windows, macOS, Linux packages, and Phosh; PocketMarketOS packages include the same profile UI and use the mobile UI unchanged (BACCUS_FORM_FACTOR=pocketmarketos, address field not stretched)")
lines.append("extensions: store label Firefox only; automatic install, enablement check, list, tap opens settings page; real store install and AdGuard effectiveness not verified on devices")
lines.append("not verified: real devices (iOS/Android), iOS launch/page rendering/child-process launch/JIT reporting, TrollStore install, Tor real connection, extension store install/enablement")
out = os.path.join(staging, "MANIFEST.txt")
with open(out, "w", encoding="utf-8") as f:
    f.write("\n".join(lines) + "\n")
print(out)
PY
}
check_reynard() {
    for v in BACCUS_PATCH_STATUS_IOS BACCUS_PATCH_STATUS_ANDROID BACCUS_PATCH_STATUS_DESKTOP BACCUS_PATCH_STATUS_SPIDERMONKEY BACCUS_IOS_ENGINE_PROVENANCE BACCUS_IOS_LICENSE_NOTE; do
        eval "val=\${$v:-}"
        [ -n "$val" ] || die "not recorded: $v (set it at packaging time; engine targets without a payload record no-engine)"
        case "$val" in
            *[Oo]fficial\ build*|*[Oo]fficial\ GeckoView*|*[Oo]fficial\ Firefox\ build*|*[Pp]rebuilt*|*bundled\ with*|*既製*|*not\ recorded*)
                die "prebuilt engine recorded in $v: $val" ;;
        esac
    done
    FOUND="$(find "$STAGING" \( -iname '*reynard*' -o -iname '*.tipa' -o -iname 'geckoview-*.aar' -o -iname '*official*' \) -print)"
    TEXTFOUND="$(grep -r -i -l -e 'official build' -e 'official Firefox' -e 'patches not applied' -e 'bundled with Reynard' --include='MANIFEST.txt' --include='DESKTOP-ENGINE.txt' --include='ENGINE-STATUS.txt' "$STAGING" 2>/dev/null || true)"
    if [ -n "$TEXTFOUND" ]; then
        FOUND="$FOUND
$TEXTFOUND (prebuilt engine recorded in manifest text)"
    fi
    IPA="$STAGING/engine/ios/Baccus-v$VERSION-arm64.ipa"
    if [ -f "$IPA" ]; then
        if python3 -c 'import sys,zipfile; n=zipfile.ZipFile(sys.argv[1]).namelist(); bad=[x for x in n if "reynard" in x.lower() or "openin" in x.lower() or x.endswith("GeckoView.framework/GeckoView") or "libswift" in x.lower() or x.endswith("BaccusUI.dylib")]; sys.exit(0 if bad else 1)' "$IPA"; then
            FOUND="$FOUND
$IPA (contains Reynard app parts: Reynard binary/OpenIn/GeckoView binary/libswift/BaccusUI.dylib)"
        fi
    fi
    if [ -n "$FOUND" ]; then
        echo "Reynard app parts in staging:" >&2
        echo "$FOUND" >&2
        die "remove the files above"
    fi
}
package_all() {
    need "$STAGING/shell"
    for n in $SHELL_FILES; do
        need "$STAGING/shell/$n"
    done
    [ "$(basename "$STAGING")" = "binaries" ] || die "staging dir must be named binaries: $STAGING"
    case "$SRC_STAGE" in
        ""|"/") die "bad BACCUS_SRC_STAGE_DIR: $SRC_STAGE" ;;
    esac
    need "$RELEASE/Baccus-v$VERSION-arm64.ipa"
    need "$RELEASE/Baccus-v$VERSION-arm64.apk"
    mkdir -p "$STAGING/engine/ios" "$STAGING/engine/android"
    cp "$RELEASE/Baccus-v$VERSION-arm64.ipa" "$STAGING/engine/ios/Baccus-v$VERSION-arm64.ipa"
    cp "$RELEASE/Baccus-v$VERSION-arm64.apk" "$STAGING/engine/android/Baccus-v$VERSION-arm64.apk"
    cmp "$RELEASE/Baccus-v$VERSION-arm64.ipa" "$STAGING/engine/ios/Baccus-v$VERSION-arm64.ipa"
    cmp "$RELEASE/Baccus-v$VERSION-arm64.apk" "$STAGING/engine/android/Baccus-v$VERSION-arm64.apk"
    check_reynard
    gen_manifest
    mkdir -p "$RELEASE" "$SRC_STAGE"
    rm -rf "$SRC_STAGE/Baccus"
    mkdir -p "$SRC_STAGE/Baccus"
    (cd "$ROOT" && tar --exclude='./build' --exclude='./.build' --exclude='.git' \
        --exclude='./release' --exclude='./platform/desktop/tor' --exclude='__pycache__' --exclude='*.pyc' --exclude='*.a' \
        --exclude='*.ipa' --exclude='*.apk' --exclude='*.tipa' --exclude='*.pdb' --exclude='*.idsig' --exclude='./.ios-gecko-build.*' -cf - .) \
        | (cd "$SRC_STAGE/Baccus" && tar --no-same-owner -xf -)
    mkdir -p "$SRC_STAGE/Baccus/build"
    for f in build/mozconfig.baccus-ios build/verify-checklist.md; do
        if [ -f "$ROOT/$f" ]; then
            cp "$ROOT/$f" "$SRC_STAGE/Baccus/$f"
        else
            echo "warning: not in source archive: $f" >&2
        fi
    done
    if [ -d "$ROOT/build/ios-sdk-overlay" ]; then
        cp -R "$ROOT/build/ios-sdk-overlay" "$SRC_STAGE/Baccus/build/ios-sdk-overlay"
    fi
    if find "$SRC_STAGE/Baccus" \( -iname '*reynard*' -o -iname '*.tipa' -o -iname '*.ipa' -o -iname '*.apk' -o -name 'build-prototype.sh' -o -name 'patch-xul.py' \) -print | grep -q .; then
        find "$SRC_STAGE/Baccus" \( -iname '*reynard*' -o -iname '*.tipa' -o -iname '*.ipa' -o -iname '*.apk' -o -name 'build-prototype.sh' -o -name 'patch-xul.py' \) -print >&2
        die "Reynard or package file in source staging"
    fi
    XZ_OPT="${XZ_OPT:--9e}"
    export XZ_OPT
    echo "pack $RELEASE/Baccus-v$VERSION-source.tar.xz"
    tar --owner=0 --group=0 --numeric-owner -cJf "$RELEASE/Baccus-v$VERSION-source.tar.xz" -C "$SRC_STAGE" Baccus
    echo "pack $RELEASE/Baccus-v$VERSION-binaries.tar.xz"
    tar --owner=0 --group=0 --numeric-owner -cJf "$RELEASE/Baccus-v$VERSION-binaries.tar.xz" -C "$(dirname "$STAGING")" binaries
    xz -t "$RELEASE/Baccus-v$VERSION-source.tar.xz"
    xz -t "$RELEASE/Baccus-v$VERSION-binaries.tar.xz"
    ls -la "$RELEASE/Baccus-v$VERSION-source.tar.xz" "$RELEASE/Baccus-v$VERSION-binaries.tar.xz"
    sha256sum "$RELEASE/Baccus-v$VERSION-source.tar.xz" "$RELEASE/Baccus-v$VERSION-binaries.tar.xz"
    for f in "$RELEASE/Baccus-v$VERSION-arm64.ipa" "$RELEASE/Baccus-v$VERSION-arm64.apk"; do
        if [ -f "$f" ]; then
            ls -la "$f"
            sha256sum "$f"
        else
            echo "warning: not in release dir: $f" >&2
        fi
    done
}
verify_release() {
    check_features
    python3 - "$ROOT" "$STAGING" "$RELEASE" "$VERSION" <<'PY'
import hashlib
import json
import os
import plistlib
import re
import subprocess
import sys
import tarfile
import urllib.parse
import zipfile

root, staging, release, version = sys.argv[1:5]
fails = []

def check(label, ok, detail=""):
    print("%s %s %s" % ("ok" if ok else "FAIL", label, detail))
    if not ok:
        fails.append(label)

def sha256(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1048576), b""):
            h.update(chunk)
    return h.hexdigest()

names = ["Baccus-v%s-arm64.ipa" % version, "Baccus-v%s-arm64.apk" % version,
         "Baccus-v%s-source.tar.xz" % version, "Baccus-v%s-binaries.tar.xz" % version]
for name in names:
    path = os.path.join(release, name)
    check("exists " + name, os.path.isfile(path),
          "%d bytes sha256 %s" % (os.path.getsize(path), sha256(path)) if os.path.isfile(path) else "")
xz_ok = {}
for name in names[2:]:
    path = os.path.join(release, name)
    if os.path.isfile(path):
        rc = subprocess.run(["xz", "-t", path]).returncode
        xz_ok[name] = rc == 0
        check("xz -t " + name, rc == 0, "exit %d" % rc)

ipa = os.path.join(release, names[0])
if os.path.isfile(ipa):
    z = zipfile.ZipFile(ipa)
    ns = z.namelist()
    bad = [n for n in ns if "reynard" in n.lower() or "openin" in n.lower()
           or n.endswith("GeckoView.framework/GeckoView") or "libswift" in n.lower()
           or n.endswith("BaccusUI.dylib")]
    check("ipa entries", len(ns) > 0, str(len(ns)))
    check("ipa reynard parts zero", not bad, str(bad[:5]))
    xul = "Payload/Baccus.app/Frameworks/XUL"
    check("ipa XUL status", True,
          "%d bytes" % z.getinfo(xul).file_size if xul in ns else "absent, shell only")
    dylibs = [n for n in ns if n.startswith("Payload/Baccus.app/Frameworks/lib") and n.endswith(".dylib")]
    check("ipa lib dylibs status", True, str(len(dylibs)))
    feat = [n for n in ns if n.endswith("features.json")]
    count = len(json.loads(z.read(feat[0]))) if feat else -1
    check("ipa features.json 444", count == 444, str(count))
    plist = plistlib.loads(z.read("Payload/Baccus.app/Info.plist"))
    check("ipa Info.plist", plist.get("CFBundleIdentifier") == "app.kyrokage-ame.baccus"
          and plist.get("CFBundleShortVersionString") == version,
          "%s %s minOS %s" % (plist.get("CFBundleIdentifier"),
                               plist.get("CFBundleShortVersionString"), plist.get("MinimumOSVersion")))
    ini = [n for n in ns if n.endswith("application.ini")]
    text = z.read(ini[0]).decode("utf-8", "replace") if ini else ""
    check("ipa application.ini status", ("Version=" in text) == bool(ini),
          [ln for ln in text.splitlines() if ln.startswith(("Version=", "BuildID="))].__repr__())
    check("ipa home/welcome", "Payload/Baccus.app/home/home.html" in ns
          and "Payload/Baccus.app/welcome/welcome.html" in ns)

apk = os.path.join(release, names[1])
if os.path.isfile(apk):
    z = zipfile.ZipFile(apk)
    ns = z.namelist()
    for label, suffix in [("libxul.so", "libxul.so"), ("libtor.so", "libtor.so"), ("omni.ja", "omni.ja")]:
        hits = [(n, z.getinfo(n).file_size) for n in ns if n.endswith(suffix)]
        check("apk " + label + " status", True, str(hits[:2]) if hits else "absent, shell only")
    feat = [n for n in ns if n.endswith("features.json")]
    count = len(json.loads(z.read(feat[0]))) if feat else -1
    check("apk features.json 444", count == 444, str(count))
    check("apk home/welcome", "assets/home/home.html" in ns and "assets/welcome/welcome.html" in ns)
    tools = os.environ.get("BACCUS_TOOLS", os.path.expanduser("~/workspace/tools"))
    signers = sorted(__import__("glob").glob(os.path.join(tools, "android-sdk/build-tools/*/apksigner")))
    if signers:
        env = dict(os.environ, JAVA_HOME=os.path.join(tools, "jdk"),
                   PATH=os.path.join(tools, "jdk/bin") + ":" + os.environ.get("PATH", ""))
        rc = subprocess.run([signers[-1], "verify", "--verbose", apk],
                            capture_output=True, text=True, env=env)
        check("apk apksigner verify", rc.returncode == 0,
              (rc.stdout + rc.stderr).strip().splitlines()[-1] if (rc.stdout + rc.stderr).strip() else "")
    else:
        print("skip apk apksigner verify (apksigner not found)")

src = os.path.join(release, names[2])
if os.path.isfile(src) and xz_ok.get(names[2]):
    try:
        with tarfile.open(src, "r:xz") as tar:
            members = tar.getnames()
            bad = [n for n in members if "reynard" in n.lower()
                   or n.lower().endswith((".tipa", ".ipa", ".apk", ".idsig"))
                   or os.path.basename(n) in ("build-prototype.sh", "patch-xul.py")]
            check("source entries", len(members) > 0, str(len(members)))
            check("source no reynard/package files", not bad, str(bad[:5]))
            patches = sorted(n for n in members if re.fullmatch(r"Baccus/patches/gecko/[^/]+\.patch", n))
            repo_patches = len(__import__("glob").glob(os.path.join(root, "patches/gecko/*.patch")))
            check("source gecko patches", len(patches) == repo_patches and repo_patches > 0,
                  "%d in source, %d in repo %s" % (len(patches), repo_patches, patches))
            smnojit = [n for n in members if "/patches/gecko/sm-nojit/" in n]
            check("source sm-nojit bundled", bool(smnojit), "%d entries" % len(smnojit))
            check("source no .git", not any("/.git/" in n or n.endswith("/.git") for n in members))
            for need in ["Baccus/README.md", "Baccus/README-EN.md", "Baccus/meow.toml",
                         "Baccus/LICENSE", "Baccus/NOTICE",
                         "Baccus/build/mozconfig.baccus-ios", "Baccus/build/verify-checklist.md",
                         "Baccus/generated/features.json"]:
                check("source has " + need, need in members)
            readme = tar.extractfile("Baccus/README.md").read().decode("utf-8") \
                if "Baccus/README.md" in members else ""
            check("source meow credit", "built with meow by sqmrak, https://github.com/sqmrak/meow" in readme)
            gecko_readme = tar.extractfile("Baccus/README/gecko.md").read().decode("utf-8") \
                if "Baccus/README/gecko.md" in members else ""
            check("source sm-nojit section", "## sm-nojit" in gecko_readme and "1.63" in gecko_readme and "1.85" in gecko_readme)
            license_text = tar.extractfile("Baccus/LICENSE").read().decode("utf-8", "replace") \
                if "Baccus/LICENSE" in members else ""
            check("source LICENSE MPL-2.0", "Mozilla Public License" in license_text)
            notice_text = tar.extractfile("Baccus/NOTICE").read().decode("utf-8", "replace") \
                if "Baccus/NOTICE" in members else ""
            check("source NOTICE MPL-2.0", "MPL-2.0" in notice_text)
    except Exception as exc:
        check("source tar readable", False, repr(exc))

files = ["README.md", "README-EN.md"]
for sub in ["README", "README-EN"]:
    files += [os.path.join(sub, x) for x in sorted(os.listdir(os.path.join(root, sub)))]
broken = []
total = 0
for rel in files:
    text = open(os.path.join(root, rel), encoding="utf-8").read()
    for match in re.finditer(r"\[[^\]]*\]\(([^)]+)\)", text):
        url = match.group(1).strip().split()[0].strip("<>")
        if url.startswith(("http://", "https://", "#", "mailto:")):
            continue
        total += 1
        target = urllib.parse.unquote(url.split("#")[0])
        if target and not os.path.exists(os.path.normpath(os.path.join(root, os.path.dirname(rel), target))):
            broken.append((rel, url))
check("readme relative links", not broken, "%d links, broken %s" % (total, broken[:5]))
placeholders = []
for rel in files:
    text = open(os.path.join(root, rel), encoding="utf-8").read()
    if "統合時に記入" in text or "fill in at integration" in text:
        placeholders.append(rel)
check("readme fill-in placeholders zero", not placeholders, str(placeholders))

binaries = os.path.join(release, names[3])
if os.path.isfile(binaries) and xz_ok.get(names[3]):
    try:
        with tarfile.open(binaries, "r:xz") as tar:
            members = tar.getnames()
        check("binaries entries", len(members) > 0, str(len(members)))
        bad = [n for n in members if "reynard" in n.lower() or n.lower().endswith(".tipa")]
        check("binaries no reynard/tipa names", not bad, str(bad[:5]))
        check("binaries MANIFEST", "binaries/MANIFEST.txt" in members)
        if "binaries/MANIFEST.txt" in members:
            with tarfile.open(binaries, "r:xz") as tar:
                manifest_text = tar.extractfile("binaries/MANIFEST.txt").read().decode("utf-8", "replace")
            forbidden = [w for w in ["official build", "official Firefox", "patches not applied",
                                     "bundled with Reynard", "not recorded"]
                         if w.lower() in manifest_text.lower()]
            check("binaries MANIFEST no prebuilt/unrecorded", not forbidden, str(forbidden))
        shell = [n for n in members if n.startswith("binaries/shell/Baccus-v%s-" % version)]
        check("binaries shell files 18", len(shell) == 18, str(len(shell)))
        manifest_for_desktop = ""
        if "binaries/MANIFEST.txt" in members:
            with tarfile.open(binaries, "r:xz") as tar:
                manifest_for_desktop = tar.extractfile("binaries/MANIFEST.txt").read().decode("utf-8", "replace")
        for target in ["linux-x86_64", "linux-aarch64", "win64", "win32", "win64-aarch64", "mac"]:
            check("binaries desktop " + target,
                  any(n.startswith("binaries/engine/desktop/%s/" % target) for n in members)
                  or ("desktop %s: no engine payload" % target) in manifest_for_desktop)
        for need in ["binaries/desktop-ui/profile/user.js",
                     "binaries/desktop-ui/profile/chrome/userChrome.css",
                     "binaries/desktop-ui/profile/extensions/baccus@kyrokage-ame.xpi",
                     "binaries/desktop-ui/autoconfig/baccus.cfg",
                     "binaries/desktop-ui/run-baccus.sh",
                     "binaries/desktop-ui/run-baccus.bat",
                     "binaries/desktop-ui/run-baccus.command",
                     "binaries/desktop-ui/Baccus-v%s-desktop.xpi" % version]:
            check("binaries pc ui " + need, need in members)
        check("binaries ios ipa", "binaries/engine/ios/Baccus-v%s-arm64.ipa" % version in members)
        check("binaries android apk", "binaries/engine/android/Baccus-v%s-arm64.apk" % version in members)
        check("binaries spidermonkey js",
              "binaries/engine/spidermonkey/Baccus-v%s-linux-x86_64-js" % version in members)
    except Exception as exc:
        check("binaries tar readable", False, repr(exc))

linux_zip = os.path.join(release, "Baccus-v%s-linux-packages.zip" % version)
check("exists Baccus-v%s-linux-packages.zip" % version, os.path.isfile(linux_zip),
      "%d bytes sha256 %s" % (os.path.getsize(linux_zip), sha256(linux_zip)) if os.path.isfile(linux_zip) else "")
if os.path.isfile(linux_zip):
    z = zipfile.ZipFile(linux_zip)
    ns = z.namelist()
    check("linux packages entries", len(ns) > 0, str(len(ns)))
    check("linux packages MANIFEST/SHA256SUMS", "MANIFEST.txt" in ns and "SHA256SUMS" in ns)
    bad = [n for n in ns if "reynard" in n.lower() or n.lower().endswith(".tipa")]
    check("linux packages no reynard/tipa names", not bad, str(bad[:5]))
    if "MANIFEST.txt" in ns:
        text = z.read("MANIFEST.txt").decode("utf-8", "replace")
        check("linux packages engine status lines", "engine contents by architecture:" in text)
        forbidden = [w for w in ["official build", "patches not applied", "bundled with Reynard"]
                     if w.lower() in text.lower()]
        check("linux packages MANIFEST no prebuilt", not forbidden, str(forbidden))
    import io as _io, lzma as _lzma
    def _tar_names(data):
        with tarfile.open(fileobj=_io.BytesIO(data)) as _tar:
            return _tar.getnames()
    _pocket = [n for n in ns if "PocketMarketOS" in n and n.endswith(".tar.xz")]
    _phosh = [n for n in ns if "phosh-tar-xz" in n]
    _linux = [n for n in ns if "-tar-xz-" in n and "phosh" not in n and "Pocket" not in n]
    check("linux packages pocket/phosh/linux tar present", bool(_pocket and _phosh and _linux),
          "%d/%d/%d" % (len(_pocket), len(_phosh), len(_linux)))
    if _pocket:
        _names = _tar_names(_lzma.decompress(z.read(_pocket[0])))
        check("pocketmarketos mobile ui included",
              any(n.endswith("profile/extensions/baccus@kyrokage-ame.xpi") for n in _names)
              and any(n.endswith("profile/chrome/userChrome.css") for n in _names),
              _pocket[0])
    if _phosh:
        _names = _tar_names(_lzma.decompress(z.read(_phosh[0])))
        check("phosh pc ui included",
              any(n.endswith("profile/extensions/baccus@kyrokage-ame.xpi") for n in _names)
              and any(n.endswith("profile/chrome/userChrome.css") for n in _names), _phosh[0])
    if _linux:
        _names = _tar_names(_lzma.decompress(z.read(_linux[0])))
        check("linux pc ui included",
              any(n.endswith("profile/extensions/baccus@kyrokage-ame.xpi") for n in _names)
              and any(n.endswith("profile/chrome/userChrome.css") for n in _names), _linux[0])

linux_shell = os.path.join(staging, "shell/Baccus-v%s-linux-x86-64" % version)
if os.path.isfile(linux_shell):
    rc = subprocess.run([linux_shell, "--help"], capture_output=True, text=True, timeout=10)
    check("linux x86-64 shell runs", rc.returncode == 0 and "features: 444" in rc.stdout,
          rc.stdout.replace("\n", " / "))
else:
    print("skip linux x86-64 shell run (not in staging: %s)" % linux_shell)

print("verify result: %s (%d failures)" % ("ok" if not fails else "FAIL", len(fails)))
sys.exit(1 if fails else 0)
PY
}
case "$MODE" in
    shell) build_shell ;;
    manifest) gen_manifest ;;
    package) package_all ;;
    verify) verify_release ;;
    all) build_shell; package_all ;;
esac
