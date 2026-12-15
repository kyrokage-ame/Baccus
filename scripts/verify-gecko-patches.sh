#!/bin/sh
set -e
DEST="${1:-}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
if [ -z "$DEST" ]; then
    echo "usage: verify-gecko-patches.sh <gecko-source-dir>" >&2
    exit 2
fi
status=0
for patch in "$ROOT"/patches/gecko/*.patch; do
    if git -C "$DEST" apply --reverse --check "$patch" 2>/dev/null; then
        echo "applied $patch"
    elif git -C "$DEST" apply --check "$patch" 2>/dev/null; then
        echo "applicable $patch"
    else
        echo "conflict $patch"
        status=1
    fi
done
if [ "$status" -ne 0 ]; then
    echo "conflict $DEST"
    exit 1
fi
echo "ok $DEST"
