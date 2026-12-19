#!/bin/sh
set -e
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="${1:-$ROOT/release/Baccus-v1.0-arm64.ipa}"
case "$OUT" in
    /*) ;;
    *) OUT="$PWD/$OUT" ;;
esac
TOOLS="${BACCUS_TOOLS:-$HOME/workspace/tools}"
GECKO="$ROOT/platform/ios/gecko"
ENGINE_BIN="${BACCUS_IOS_ENGINE_BIN:-$HOME/workspace/iphone7-browser/engine-src/obj-baccus-ios/dist/bin}"
CLANG="$TOOLS/theos/toolchain/linux/iphone/bin/clang"
LDID="$TOOLS/ldid"
SDK="$TOOLS/theos/sdks/iPhoneOS15.6.sdk"
if [ ! -f "$ENGINE_BIN/XUL" ]; then
    echo "self-built XUL not found in $ENGINE_BIN; run scripts/build-gecko-ios.sh first" >&2
    exit 1
fi
cd "$ROOT"
export THEOS="$TOOLS/theos"
export MEOW_TC="$TOOLS/theos/toolchain/linux/iphone/bin"
export MEOW_CLANG="$CLANG"
export MEOW_LDID="$LDID"
export MEOW_SDK_ARM64="$SDK"
MEOW="${MEOW:-$TOOLS/meow-src/target/release/meow}"
TOR_A="${BACCUS_TOR_A:-}"
if [ -z "$TOR_A" ] && [ -f "$ROOT/platform/ios/tor/tor.a" ]; then
    TOR_A="$ROOT/platform/ios/tor/tor.a"
fi
if [ -z "$TOR_A" ] && [ -f "$HOME/workspace/iphone7-browser/engine/ios/tor/tor.xcframework/ios-arm64/tor.a" ]; then
    TOR_A="$HOME/workspace/iphone7-browser/engine/ios/tor/tor.xcframework/ios-arm64/tor.a"
fi
if [ -z "$TOR_A" ] || [ ! -f "$TOR_A" ]; then
    echo "tor.a not found; set BACCUS_TOR_A to Tor.framework ios-arm64 tor.a" >&2
    exit 1
fi
if [ -d /dev/shm ] && [ -w /dev/shm ]; then
    WORK="$(mktemp -d /dev/shm/baccus-ios.XXXXXX)"
else
    WORK="$(mktemp -d)"
fi
STAGE="$(mktemp -d "$ROOT/.ios-stage.XXXXXX")"
cleanup() {
    rm -rf "$WORK" "$STAGE"
}
trap cleanup EXIT
PROJECT="$WORK/project"
mkdir -p "$PROJECT/platform" "$(dirname "$OUT")"
cp "$ROOT/meow.toml" "$PROJECT/meow.toml"
cp -R "$ROOT/platform/ios" "$PROJECT/platform/ios"
mkdir -p "$PROJECT/platform/ios/tor"
cp "$TOR_A" "$PROJECT/platform/ios/tor/tor.a"
"$MEOW" -C "$PROJECT" build Baccus
APP="$STAGE/unpack/Payload/Baccus.app"
mkdir -p "$APP"
cp "$PROJECT/build/arm64/Baccus" "$APP/Baccus"
cp -R "$PROJECT/platform/ios/Resources/." "$APP/"
test -x "$APP/Baccus"
mkdir -p "$APP/Frameworks/GeckoView.framework/Frameworks" \
    "$APP/PlugIns/Baccus Helper.appex"
tar -chf - -C "$ENGINE_BIN" \
    --exclude='./Test*' --exclude='./test_*' --exclude='./*_unittest' --exclude='./xpcshell' --exclude='./pk12util' --exclude='./pingsender' --exclude='./plugin-container' --exclude='./certutil' --exclude='./XUL' --exclude='./lib*.dylib' --exclude='./.lldbinit' --exclude='./.purgecaches' --exclude='./dependentlibs.list.gtest' --exclude='./*.idsig' . \
    | tar -xf - -C "$APP/Frameworks/GeckoView.framework/Frameworks"
cp "$ENGINE_BIN/XUL" "$APP/Frameworks/XUL"
DEFAULT_THEME_SRC="${BACCUS_GECKO_SRC:-$HOME/workspace/iphone7-browser/engine-src/firefox-162.0}/toolkit/mozapps/extensions/default-theme"
if [ -d "$DEFAULT_THEME_SRC" ]; then
    mkdir -p "$APP/Frameworks/GeckoView.framework/Frameworks/default-theme"
    cp -R "$DEFAULT_THEME_SRC/." \
        "$APP/Frameworks/GeckoView.framework/Frameworks/default-theme/"
    echo "resource default-theme file:default-theme/" \
        >> "$APP/Frameworks/GeckoView.framework/Frameworks/chrome.manifest"
fi
for lib in "$ENGINE_BIN"/lib*.dylib; do
    cp "$lib" "$APP/Frameworks/$(basename "$lib")"
done

CFLAGS="-target arm64-apple-ios15.0 -isysroot $SDK -fobjc-arc -Os -Wno-deprecated-declarations"
LDFLAGS="-target arm64-apple-ios15.0 -isysroot $SDK -framework Foundation -framework UIKit -Wl,-platform_version,ios,15.0,15.6"
"$CLANG" $CFLAGS "$GECKO/BCGecko.m" "$GECKO/Helper/BaccusHelperMain.m" \
    $LDFLAGS -Wl,-rpath,@executable_path/../../Frameworks \
    -Wl,-rpath,@loader_path/../../Frameworks \
    "$ENGINE_BIN/XUL" \
    -o "$APP/PlugIns/Baccus Helper.appex/Baccus Helper"
"$CLANG" $CFLAGS -dynamiclib "$GECKO/GeckoViewStub.m" \
    $LDFLAGS -Wl,-install_name,@rpath/GeckoView.framework/GeckoView \
    -Wl,-rpath,@executable_path/Frameworks \
    -Wl,-rpath,@loader_path/.. \
    -o "$APP/Frameworks/GeckoView.framework/GeckoView"
cp "$GECKO/GeckoViewInfo.plist" \
    "$APP/Frameworks/GeckoView.framework/Info.plist"
CLANGXX="$TOOLS/theos/toolchain/linux/iphone/bin/clang++"
DRM_DIR="$APP/Frameworks/GeckoView.framework/Frameworks/gmp-baccus-drm/1.0"
mkdir -p "$DRM_DIR" "$WORK/drm"
for src in baccus_drm baccus_aes128 baccus_sha256 baccus_gmp_cdm; do
    "$CLANG" -target arm64-apple-ios15.0 -isysroot "$SDK" -Os -std=c99 \
        -fvisibility=hidden -c "$ROOT/core/drm/$src.c" -o "$WORK/drm/$src.o"
done
"$CLANGXX" -target arm64-apple-ios15.0 -isysroot "$SDK" -Os -std=c++17 \
    -fno-exceptions -fno-rtti -fvisibility=hidden \
    -c "$ROOT/core/drm/gmp_shim/baccus_cdm_shim.cpp" -o "$WORK/drm/baccus_cdm_shim.o"
"$CLANGXX" -target arm64-apple-ios15.0 -isysroot "$SDK" -dynamiclib \
    "$WORK/drm/baccus_drm.o" "$WORK/drm/baccus_aes128.o" \
    "$WORK/drm/baccus_sha256.o" "$WORK/drm/baccus_gmp_cdm.o" \
    "$WORK/drm/baccus_cdm_shim.o" \
    -Wl,-platform_version,ios,15.0,15.6 \
    -Wl,-install_name,@rpath/libbaccus-drm.dylib \
    -o "$DRM_DIR/libbaccus-drm.dylib"
cp "$ROOT/core/drm/baccus-drm-manifest.json" "$DRM_DIR/manifest.json"
"$CLANG" -target arm64-apple-ios15.0 -isysroot "$SDK" -Os \
    "$GECKO/ts_ptrace_jit.c" \
    -Wl,-platform_version,ios,15.0,15.6 -o "$APP/ts_ptrace_jit"
cp "$GECKO/Helper/Info.plist" "$APP/PlugIns/Baccus Helper.appex/Info.plist"
chmod +x "$APP/Baccus" "$APP/ts_ptrace_jit" \
    "$APP/PlugIns/Baccus Helper.appex/Baccus Helper" "$APP/Frameworks/XUL"

rm -rf "$PROJECT"
INSTALL_NAME_TOOL="$TOOLS/theos/toolchain/linux/iphone/bin/install_name_tool"
"$INSTALL_NAME_TOOL" -rpath \
    "@executable_path/../Frameworks/ChannelPrefs.framework" \
    "@loader_path" "$APP/Frameworks/XUL" \
    || "$INSTALL_NAME_TOOL" -add_rpath "@loader_path" "$APP/Frameworks/XUL"
for lib in "$APP/Frameworks/"*.dylib; do
    "$INSTALL_NAME_TOOL" -add_rpath "@loader_path" "$lib"
done
for lib in \
    "$APP/Frameworks/GeckoView.framework/Frameworks/gmp-clearkey/0.1/libclearkey.dylib" \
    "$APP/Frameworks/GeckoView.framework/Frameworks/gmp-baccus-drm/1.0/libbaccus-drm.dylib" \
    "$APP/Frameworks/GeckoView.framework/Frameworks/gmp-fake/1.0/libfake.dylib" \
    "$APP/Frameworks/GeckoView.framework/Frameworks/gmp-fakeopenh264/1.0/libfakeopenh264.dylib"; do
    "$INSTALL_NAME_TOOL" -add_rpath "@loader_path/../../../.." "$lib"
done
STRIP="$TOOLS/theos/toolchain/linux/iphone/bin/strip"
for macho in "$APP/Baccus" "$APP/ts_ptrace_jit" \
    "$APP/PlugIns/Baccus Helper.appex/Baccus Helper" \
    "$APP/Frameworks/XUL" "$APP/Frameworks/"*.dylib \
    "$APP/Frameworks/GeckoView.framework/GeckoView" \
    "$APP/Frameworks/GeckoView.framework/Frameworks/gmp-clearkey/0.1/libclearkey.dylib" \
    "$APP/Frameworks/GeckoView.framework/Frameworks/gmp-baccus-drm/1.0/libbaccus-drm.dylib" \
    "$APP/Frameworks/GeckoView.framework/Frameworks/gmp-fake/1.0/libfake.dylib" \
    "$APP/Frameworks/GeckoView.framework/Frameworks/gmp-fakeopenh264/1.0/libfakeopenh264.dylib"; do
    "$STRIP" -x "$macho"
done
sign() {
    _name="$(basename "$2")"
    _id="${3:-$_name}"
    cp "$2" "$WORK/$_name"
    if [ -n "$1" ]; then
        "$LDID" -I"$_id" -S"$1" "$WORK/$_name"
    else
        "$LDID" -I"$_id" -S "$WORK/$_name"
    fi
    cp "$WORK/$_name" "$2"
    rm -f "$WORK/$_name"
}
for macho in "$APP/Frameworks/XUL" "$APP/Frameworks/"*.dylib \
    "$APP/Frameworks/GeckoView.framework/GeckoView" \
    "$APP/Frameworks/GeckoView.framework/Frameworks/gmp-clearkey/0.1/libclearkey.dylib" \
    "$APP/Frameworks/GeckoView.framework/Frameworks/gmp-baccus-drm/1.0/libbaccus-drm.dylib" \
    "$APP/Frameworks/GeckoView.framework/Frameworks/gmp-fake/1.0/libfake.dylib" \
    "$APP/Frameworks/GeckoView.framework/Frameworks/gmp-fakeopenh264/1.0/libfakeopenh264.dylib"; do
    sign "" "$macho"
done
sign "$GECKO/Helper/entitlements.plist" "$APP/PlugIns/Baccus Helper.appex/Baccus Helper" "app.kyrokage-ame.baccus.Helper"
sign "$GECKO/ts_ptrace_jit.entitlements.plist" "$APP/ts_ptrace_jit"
sign "$GECKO/entitlements.plist" "$APP/Baccus" "app.kyrokage-ame.baccus"
find "$STAGE/unpack" -type d -exec chmod 755 {} +
find "$STAGE/unpack" -type f -exec chmod 644 {} +
chmod 755 "$APP/Baccus" "$APP/ts_ptrace_jit" \
    "$APP/PlugIns/Baccus Helper.appex/Baccus Helper" \
    "$APP/Frameworks/XUL" "$APP/Frameworks/"*.dylib \
    "$APP/Frameworks/GeckoView.framework/GeckoView" \
    "$APP/Frameworks/GeckoView.framework/Frameworks/gmp-clearkey/0.1/libclearkey.dylib" \
    "$APP/Frameworks/GeckoView.framework/Frameworks/gmp-baccus-drm/1.0/libbaccus-drm.dylib" \
    "$APP/Frameworks/GeckoView.framework/Frameworks/gmp-fake/1.0/libfake.dylib" \
    "$APP/Frameworks/GeckoView.framework/Frameworks/gmp-fakeopenh264/1.0/libfakeopenh264.dylib"

python3 - "$APP" <<'PYEOF'
import os, plistlib, sys
app = sys.argv[1]
bad = []
for root, dirs, files in os.walk(app):
    if "Info.plist" in files:
        path = os.path.join(root, "Info.plist")
        with open(path, "rb") as f:
            info = plistlib.load(f)
        exe = info.get("CFBundleExecutable")
        if not exe or not os.path.isfile(os.path.join(root, exe)):
            bad.append(path)
if bad:
    print("invalid Info.plist: " + ", ".join(bad), file=sys.stderr)
    sys.exit(1)
PYEOF
rm -f "$OUT"
(cd "$STAGE/unpack" && zip -qr "$OUT" Payload)
echo "$OUT"
ls -l "$OUT"
