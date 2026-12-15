#!/bin/sh
set -eu
HERE=$(cd "$(dirname "$0")/.." && pwd)
TARGET=${1:?linux-x86_64|linux-aarch64|android-aarch64|android-x86_64|fenix-aarch64|browser-linux|macos-aarch64|ios-aarch64|ios-sim-aarch64}
SRC=$(realpath -m "${2:-gecko}")
export MOZCONFIG="$HERE/mozconfigs/$TARGET"
export MOZ_OBJDIR="${MOZ_OBJDIR:-$(realpath -m "obj-$TARGET")}"
test -f "$MOZCONFIG"
cd "$SRC"
./mach configure
case "$TARGET" in
  fenix-*) ./mach build && ./mach gradle :fenix:assembleFenixNightly ;;
  browser-*) ./mach build ;;
  *) ./mach build -j"${JOBS:-$(nproc)}" binaries || ./mach build ;;
esac
echo "$MOZ_OBJDIR"
