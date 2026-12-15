#!/bin/sh
set -e
TARGET="${1:-js}"
DEST="${2:-gecko}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
case "$TARGET" in
    js) MOZCONFIG_NAME=".mozconfig.baccus-js" ;;
    linux) MOZCONFIG_NAME=".mozconfig.baccus" ;;
    android) MOZCONFIG_NAME=".mozconfig.baccus-android" ;;
    ios) MOZCONFIG_NAME=".mozconfig.baccus-ios" ;;
    js-nojit) MOZCONFIG_PATH="$ROOT/patches/gecko/sm-nojit/mozconfigs/linux-x86_64" ;;
    *) echo "unknown target $TARGET" >&2; exit 2 ;;
esac
sh "$ROOT/scripts/fetch-gecko.sh" 162.0 "$DEST"
sh "$ROOT/scripts/apply-gecko-patches.sh" "$DEST"
cd "$DEST"
MOZCONFIG="${MOZCONFIG_PATH:-$PWD/$MOZCONFIG_NAME}" ./mach configure
MOZCONFIG="${MOZCONFIG_PATH:-$PWD/$MOZCONFIG_NAME}" ./mach build
echo "built $TARGET in $DEST"
