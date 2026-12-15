#!/bin/sh
set -e
VERSION="${1:-162.0}"
DEST="${2:-gecko}"
SHA256="a153aa09209517df35a7adf2c74a2b91d10f0a7f39603387e6cd926c3074d635"
URL="https://archive.mozilla.org/pub/firefox/releases/$VERSION/source/firefox-$VERSION.source.tar.xz"
TARBALL="firefox-$VERSION.source.tar.xz"
if [ -f "$DEST/browser/config/version.txt" ]; then
    echo "$DEST already present"
    exit 0
fi
if [ ! -f "$TARBALL" ]; then
    curl -L -o "$TARBALL" "$URL"
fi
if [ "$VERSION" = "162.0" ]; then
    echo "$SHA256  $TARBALL" | sha256sum -c -
fi
tar -xf "$TARBALL"
rm -rf "$DEST"
mv "firefox-$VERSION" "$DEST"
echo "$DEST $VERSION"
