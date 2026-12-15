#!/bin/sh
set -eu
HERE=$(cd "$(dirname "$0")/.." && pwd)
OCTANE_REPO=https://github.com/chromium/octane.git
OCTANE_REV=570ad1ccfe86e3eecba0636c8f932ac08edec517
if [ ! -d "$HERE/bench/octane/.git" ]; then
  git init -q "$HERE/bench/octane"
  git -C "$HERE/bench/octane" fetch -q --depth 1 "$OCTANE_REPO" "$OCTANE_REV"
  git -C "$HERE/bench/octane" checkout -q FETCH_HEAD
fi
echo "$HERE/bench/octane"
