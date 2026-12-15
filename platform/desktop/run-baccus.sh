#!/bin/sh
set -eu
here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
repo=$(CDPATH= cd -- "$here/../.." && pwd)
profile=${BACCUS_PROFILE:-"$HOME/.local/share/baccus/profile"}
firefox=${BACCUS_FIREFOX:-}
if [ -z "$firefox" ]; then
  for candidate in \
    "$here/../../firefox/firefox" \
    "$repo/../staging/binaries/engine/desktop/linux-x86_64/firefox/firefox" \
    "$repo/../engine/desktop/linux-x86_64/firefox/firefox" \
    "$repo/firefox/firefox" \
    "$(command -v firefox || true)"; do
    if [ -n "$candidate" ] && [ -x "$candidate" ]; then
      firefox=$candidate
      break
    fi
  done
fi
if [ -z "$firefox" ] || [ ! -x "$firefox" ]; then
  echo "firefox binary not found: set BACCUS_FIREFOX" >&2
  exit 1
fi
mkdir -p "$profile/chrome" "$profile/extensions" "$profile/welcome" "$profile/icons" "$profile/tor/data"
cp "$repo/profile/user.js" "$profile/user.js"
cp "$repo/profile/chrome/userChrome.css" "$profile/chrome/userChrome.css"
cp "$repo/profile/chrome/userContent.css" "$profile/chrome/userContent.css"
cp "$repo/profile/welcome/"* "$profile/welcome/"
cp "$repo/profile/extensions/"*.xpi "$profile/extensions/"
case "$(uname -m)" in
  x86_64|amd64) tor_target=linux-x86_64 ;;
  aarch64|arm64) tor_target=linux-aarch64 ;;
  *) tor_target= ;;
esac
if [ -n "$tor_target" ] && [ -d "$repo/platform/desktop/tor/$tor_target" ]; then
  cp "$repo/platform/desktop/tor/$tor_target/"* "$profile/tor/"
  cp "$repo/platform/desktop/tor/data/"* "$profile/tor/data/"
  chmod +x "$profile/tor/tor" 2>/dev/null || true
fi
cp "$repo/icons/variants/"*-512.png "$profile/icons/" 2>/dev/null || true
variant=${BACCUS_ICON:-white}
case "$variant" in
  blue|white|dark|black|mono) ;;
  *) variant=white ;;
esac
apps="$HOME/.local/share/applications"
if [ -d "$HOME/.local/share" ]; then
  mkdir -p "$apps"
  cat > "$apps/baccus.desktop" <<DESKTOP
[Desktop Entry]
Type=Application
Name=Baccus
Exec=$here/run-baccus.sh %u
Icon=$profile/icons/$variant-512.png
Terminal=false
Categories=Network;WebBrowser;
DESKTOP
fi
exec "$firefox" -profile "$profile" -no-remote "$@"
