#!/bin/sh
set -e
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="${1:-$ROOT/release/Baccus-v1.0-arm64.ipa}"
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
COPIED=0
if [ ! -f "$ROOT/platform/ios/tor/tor.a" ]; then
    cp "$TOR_A" "$ROOT/platform/ios/tor/tor.a"
    COPIED=1
fi
WORK="$(mktemp -d "$ROOT/.ios-gecko-build.XXXXXX")"
STASH=""
cleanup() {
    if [ "$COPIED" = "1" ]; then
        rm -f "$ROOT/platform/ios/tor/tor.a"
    fi
    rm -rf "$WORK"
    if [ -L "$ROOT/build" ]; then
        rm -f "$ROOT/build"
    fi
    if [ -n "$STASH" ] && [ -d "$STASH" ]; then
        mv "$STASH" "$ROOT/build"
    fi
}
trap cleanup EXIT
if [ -d "$ROOT/build" ] && [ ! -L "$ROOT/build" ]; then
    STASH="$WORK/build-stash"
    mv "$ROOT/build" "$STASH"
fi
rm -rf /tmp/baccus-meow-build
mkdir -p /tmp/baccus-meow-build "$(dirname "$OUT")"
ln -s /tmp/baccus-meow-build "$ROOT/build"
"$MEOW" doctor
"$MEOW" build Baccus-ipa
rm -f "$ROOT/build"
if [ -n "$STASH" ] && [ -d "$STASH" ]; then
    mv "$STASH" "$ROOT/build"
    STASH=""
fi

mkdir -p "$WORK/unpack"
unzip -q /tmp/baccus-meow-build/Baccus_1.0.ipa -d "$WORK/unpack"
APP="$WORK/unpack/Payload/Baccus.app"
test -x "$APP/Baccus"
mkdir -p "$APP/Frameworks/GeckoView.framework/Frameworks" \
    "$APP/PlugIns/Baccus Helper.appex"
tar -chf - -C "$ENGINE_BIN" \
    --exclude='./Test*' --exclude='./test_*' --exclude='./*_unittest' . \
    | tar -xf - -C "$APP/Frameworks/GeckoView.framework/Frameworks"
cp "$ENGINE_BIN/XUL" "$APP/Frameworks/XUL"
for lib in "$ENGINE_BIN"/lib*.dylib; do
    cp "$lib" "$APP/Frameworks/$(basename "$lib")"
done
rm -f "$APP/Frameworks/GeckoView.framework/GeckoView"

CFLAGS="-target arm64-apple-ios15.0 -isysroot $SDK -fobjc-arc -Os -Wno-deprecated-declarations"
LDFLAGS="-target arm64-apple-ios15.0 -isysroot $SDK -framework Foundation -framework UIKit -Wl,-platform_version,ios,15.0,15.6"
"$CLANG" $CFLAGS "$GECKO/BCGecko.m" "$GECKO/Helper/BaccusHelperMain.m" \
    $LDFLAGS -Wl,-rpath,@executable_path/../../Frameworks \
    -o "$APP/PlugIns/Baccus Helper.appex/Baccus Helper"
"$CLANG" -target arm64-apple-ios15.0 -isysroot "$SDK" -Os \
    "$GECKO/ts_ptrace_jit.c" \
    -Wl,-platform_version,ios,15.0,15.6 -o "$APP/ts_ptrace_jit"
cp "$GECKO/Helper/Info.plist" "$APP/PlugIns/Baccus Helper.appex/Info.plist"
chmod +x "$APP/Baccus" "$APP/ts_ptrace_jit" \
    "$APP/PlugIns/Baccus Helper.appex/Baccus Helper" "$APP/Frameworks/XUL"

"$LDID" -S"$GECKO/entitlements.plist" "$APP/Baccus"
"$LDID" -S"$GECKO/Helper/entitlements.plist" \
    "$APP/PlugIns/Baccus Helper.appex/Baccus Helper"
"$LDID" -S"$GECKO/ts_ptrace_jit.entitlements.plist" "$APP/ts_ptrace_jit"
for macho in "$APP/Frameworks/XUL" "$APP/Frameworks/"*.dylib \
    "$APP/Frameworks/GeckoView.framework/Frameworks/XUL" \
    "$APP/Frameworks/GeckoView.framework/Frameworks/"*.dylib; do
    "$LDID" -S "$macho"
done

rm -f "$OUT"
(cd "$WORK/unpack" && zip -qr "$OUT" Payload)
echo "$OUT"
ls -l "$OUT"
