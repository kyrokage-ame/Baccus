#!/bin/sh
set -eu
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
GECKO_SRC="${1:-$ROOT/gecko}"
ENGINE_BIN="${2:-$GECKO_SRC/obj-baccus-ios-sim/dist/bin}"
OUT="${3:-$ROOT/harness/ios-sim/build/Baccus.app}"
SDK="$(xcrun --sdk iphonesimulator --show-sdk-path)"
TARGET="arm64-apple-ios15.0-simulator"
CFLAGS="-target $TARGET -isysroot $SDK -fobjc-arc -Os -Wno-deprecated-declarations -Wno-unused-variable"
LDFLAGS="-target $TARGET -isysroot $SDK"
FRAMEWORKS="-framework Foundation -framework UIKit -framework CoreGraphics -framework QuartzCore -framework Security -framework SystemConfiguration -framework AVFoundation -framework CoreImage -framework UserNotifications -framework LocalAuthentication -framework CoreLocation"
test -f "$ENGINE_BIN/XUL"
rm -rf "$OUT"
mkdir -p "$OUT/Frameworks/GeckoView.framework/Frameworks" \
    "$OUT/PlugIns/Baccus Helper.appex"
cp -R "$ROOT/platform/ios/Resources/." "$OUT/"
rsync -a --exclude 'Test*' --exclude 'test_*' --exclude '*_unittest' \
    --exclude 'xpcshell' --exclude 'pk12util' --exclude 'pingsender' \
    --exclude 'plugin-container' --exclude 'certutil' --exclude 'XUL' \
    --exclude 'lib*.dylib' --exclude '.lldbinit' --exclude '.purgecaches' \
    --exclude 'dependentlibs.list.gtest' --exclude '*.idsig' \
    "$ENGINE_BIN/" "$OUT/Frameworks/GeckoView.framework/Frameworks/"
cp "$ENGINE_BIN/XUL" "$OUT/Frameworks/XUL"
for lib in "$ENGINE_BIN"/lib*.dylib; do
    cp "$lib" "$OUT/Frameworks/$(basename "$lib")"
done
DEFAULT_THEME_SRC="$GECKO_SRC/toolkit/mozapps/extensions/default-theme"
if [ -d "$DEFAULT_THEME_SRC" ]; then
    mkdir -p "$OUT/Frameworks/GeckoView.framework/Frameworks/default-theme"
    cp -R "$DEFAULT_THEME_SRC/." \
        "$OUT/Frameworks/GeckoView.framework/Frameworks/default-theme/"
    echo "resource default-theme file:default-theme/" \
        >> "$OUT/Frameworks/GeckoView.framework/Frameworks/chrome.manifest"
fi
clang $CFLAGS \
    "$ROOT/platform/ios/Shell.m" \
    "$ROOT/platform/ios/Engine.m" \
    "$ROOT/platform/ios/BCGeckoBackend.m" \
    "$ROOT/platform/ios/gecko/BCGecko.m" \
    "$ROOT/harness/ios-sim/tor-stub.c" \
    $LDFLAGS $FRAMEWORKS -lz -lc++ \
    -Wl,-rpath,@executable_path/Frameworks \
    -o "$OUT/Baccus"
clang $CFLAGS \
    "$ROOT/platform/ios/gecko/BCGecko.m" \
    "$ROOT/platform/ios/gecko/Helper/BaccusHelperMain.m" \
    $LDFLAGS -framework Foundation -framework UIKit \
    -Wl,-rpath,@executable_path/../../Frameworks \
    -Wl,-rpath,@loader_path/../../Frameworks \
    "$ENGINE_BIN/XUL" \
    -o "$OUT/PlugIns/Baccus Helper.appex/Baccus Helper"
clang $CFLAGS -dynamiclib \
    "$ROOT/platform/ios/gecko/GeckoViewStub.m" \
    $LDFLAGS -framework Foundation -framework UIKit \
    -Wl,-install_name,@rpath/GeckoView.framework/GeckoView \
    -Wl,-rpath,@executable_path/Frameworks \
    -Wl,-rpath,@loader_path/.. \
    -o "$OUT/Frameworks/GeckoView.framework/GeckoView"
cp "$ROOT/platform/ios/gecko/GeckoViewInfo.plist" \
    "$OUT/Frameworks/GeckoView.framework/Info.plist"
cp "$ROOT/platform/ios/gecko/Helper/Info.plist" \
    "$OUT/PlugIns/Baccus Helper.appex/Info.plist"
clang -target "$TARGET" -isysroot "$SDK" -Os \
    "$ROOT/platform/ios/gecko/ts_ptrace_jit.c" \
    -o "$OUT/ts_ptrace_jit"
chmod +x "$OUT/Baccus" "$OUT/ts_ptrace_jit" \
    "$OUT/PlugIns/Baccus Helper.appex/Baccus Helper" "$OUT/Frameworks/XUL"
sign() {
    if [ -n "$1" ]; then
        codesign --force --sign - --timestamp=none \
            --entitlements "$1" "$2"
    else
        codesign --force --sign - --timestamp=none "$2"
    fi
}
for macho in "$OUT/Frameworks/XUL" "$OUT/Frameworks/"*.dylib \
    "$OUT/Frameworks/GeckoView.framework/GeckoView"; do
    sign "" "$macho"
done
find "$OUT/Frameworks/GeckoView.framework/Frameworks" -name '*.dylib' \
    -exec codesign --force --sign - --timestamp=none {} +
sign "" "$OUT/ts_ptrace_jit"
sign "$ROOT/harness/ios-sim/helper-entitlements.plist" \
    "$OUT/PlugIns/Baccus Helper.appex"
sign "$ROOT/harness/ios-sim/entitlements.plist" "$OUT"
codesign --verify --deep --strict "$OUT"
echo "$OUT"
du -sh "$OUT"
