#!/bin/sh
set -e
DEST="${1:-tor}"
mkdir -p "$DEST"
if command -v tor >/dev/null 2>&1; then
    cp "$(command -v tor)" "$DEST/tor"
    echo "$DEST/tor"
    exit 0
fi
if command -v arti >/dev/null 2>&1; then
    cp "$(command -v arti)" "$DEST/arti"
    echo "$DEST/arti"
    exit 0
fi
echo "tor/arti not found; install tor or arti and rerun" >&2
exit 1
