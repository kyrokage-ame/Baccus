#!/bin/sh
set -eu
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
ISIM="${ISIM:-isim}"
OUT="${1:-$ROOT/harness/isim/build/Baccus.app}"
rm -rf "$OUT"
mkdir -p "$OUT"
cp -R "$ROOT/platform/ios/Resources/." "$OUT/"
"$ISIM" cc -Os -c "$ROOT/harness/ios-sim/tor-stub.c" \
    -o "$OUT/tor-stub.o"
"$ISIM" cc -fobjc-arc -Os -Wno-deprecated-declarations \
    -Wno-unused-variable \
    -I"$ROOT/harness/isim/include" \
    -include "$ROOT/harness/isim/include/BCIsimCompat.h" \
    "$ROOT/platform/ios/Shell.m" \
    "$ROOT/platform/ios/Engine.m" \
    "$ROOT/platform/ios/BCGeckoBackend.m" \
    "$ROOT/harness/isim/BCGeckoStub.m" \
    "$OUT/tor-stub.o" \
    -framework Foundation -framework UIKit -framework CoreGraphics \
    -framework QuartzCore \
    -framework Security -framework SystemConfiguration \
    -framework AVFoundation -framework CoreImage \
    -framework UserNotifications -framework LocalAuthentication \
    -framework CoreLocation -lz \
    -o "$OUT/Baccus"
echo "$OUT"
ls -lh "$OUT/Baccus"
