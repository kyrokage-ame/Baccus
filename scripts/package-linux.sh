#!/bin/sh
set -eu
SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
REPO=$(CDPATH= cd -- "$SCRIPT_DIR/.." && pwd)
OUT=${BACCUS_LINUX_PACKAGES_OUT:-"$REPO/../build/linux-packages"}
ZIP=${BACCUS_LINUX_PACKAGES_ZIP:-"$OUT/Baccus-v1.0-linux-packages.zip"}
mkdir -p "$OUT"
exec python3 "$SCRIPT_DIR/build_linux_packages.py" --repo "$REPO" --out "$OUT" --zip "$ZIP" "$@"
