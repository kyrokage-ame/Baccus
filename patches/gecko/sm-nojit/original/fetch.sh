#!/bin/sh
set -eu
TAG=FIREFOX_153_9_0esr_RELEASE
REV=ddb95fa1bb32e33d7ed8c6b615d83b0fb18eadd1
REPO=https://github.com/mozilla-firefox/firefox.git
OCTANE_REPO=https://github.com/chromium/octane.git
OCTANE_REV=570ad1ccfe86e3eecba0636c8f932ac08edec517
HERE=$(cd "$(dirname "$0")" && pwd)
DIR=$(realpath -m "${1:-gecko}")
if ! git -C "$DIR" rev-parse --git-dir > /dev/null 2>&1; then
  git clone --depth 1 --branch "$TAG" "$REPO" "$DIR"
fi
cd "$DIR"
test "$(git rev-parse HEAD)" = "$REV"
if git apply --check "$HERE"/patches/*.patch 2>/dev/null; then
  git apply "$HERE"/patches/*.patch
elif git apply --reverse --check "$HERE"/patches/*.patch 2>/dev/null; then
  :
else
  echo "patches do not apply to $DIR" >&2
  exit 1
fi
if [ "${WITH_OCTANE:-1}" = 1 ] && [ ! -d "$HERE/bench/octane/.git" ]; then
  git init -q "$HERE/bench/octane"
  git -C "$HERE/bench/octane" fetch -q --depth 1 "$OCTANE_REPO" "$OCTANE_REV"
  git -C "$HERE/bench/octane" checkout -q FETCH_HEAD
fi
echo "$DIR"
