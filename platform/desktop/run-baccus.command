#!/bin/sh
set -eu
here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
repo=$(CDPATH= cd -- "$here/../.." && pwd)
profile=${BACCUS_PROFILE:-"$HOME/Library/Application Support/Baccus/profile"}
firefox=${BACCUS_FIREFOX:-}
if [ -z "$firefox" ]; then
  for candidate in \
    "$here/../../Firefox/Firefox.app/Contents/MacOS/firefox" \
    "/Applications/Firefox.app/Contents/MacOS/firefox"; do
    if [ -x "$candidate" ]; then
      firefox=$candidate
      break
    fi
  done
fi
if [ -z "$firefox" ] || [ ! -x "$firefox" ]; then
  echo "firefox binary not found: set BACCUS_FIREFOX" >&2
  exit 1
fi
mkdir -p "$profile/chrome" "$profile/extensions" "$profile/welcome" "$profile/tor/data"
cp "$repo/profile/user.js" "$profile/user.js"
cp "$repo/profile/chrome/userChrome.css" "$profile/chrome/userChrome.css"
cp "$repo/profile/chrome/userContent.css" "$profile/chrome/userContent.css"
cp "$repo/profile/welcome/"* "$profile/welcome/"
cp "$repo/profile/extensions/"*.xpi "$profile/extensions/"
case "$(uname -m)" in
  arm64) tor_target=macos-aarch64 ;;
  x86_64) tor_target=macos-x86_64 ;;
  *) tor_target= ;;
esac
if [ -n "$tor_target" ] && [ -d "$repo/platform/desktop/tor/$tor_target" ]; then
  cp "$repo/platform/desktop/tor/$tor_target/"* "$profile/tor/"
  cp "$repo/platform/desktop/tor/data/"* "$profile/tor/data/"
  chmod +x "$profile/tor/tor" 2>/dev/null || true
fi
exec "$firefox" -profile "$profile" -no-remote "$@"
