#!/bin/sh
set -e
DEST="${1:-gecko}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
for patch in "$ROOT"/patches/gecko/*.patch; do
    if git -C "$DEST" apply --reverse --check "$patch" 2>/dev/null; then
        echo "already-applied $patch"
    else
        git -C "$DEST" apply --check "$patch"
        git -C "$DEST" apply "$patch"
        echo "applied $patch"
    fi
done
echo "done $DEST"
