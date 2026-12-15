#!/usr/bin/env python3
import argparse
import gzip
import hashlib
import io
import json
import lzma
import os
import shutil
import struct
import subprocess
import sys
import tarfile
import tempfile
import zipfile
from pathlib import Path

VERSION = "1.0"
EPOCH = 1765756800
APP_ID = "app.kyrokage-ame.Baccus"
HOMEPAGE = "https://github.com/kyrokage-ame/Baccus"
SUMMARY = "Baccus web browser"
DESCRIPTION = (
    "Baccus 1.0 web browser for Linux. Gecko 162.0 engine with Baccus "
    "patches including sm-nojit, Baccus profile, and Baccus desktop "
    "extension. The engine binary is placed in the package engine "
    "directory at build time with the build script engine-dir option."
)
ARCHES = [
    {"token": "x86_64", "deb": "amd64", "rpm": "x86_64", "arch": "x86_64",
     "alpine": "x86_64", "xbps": "x86_64", "flatpak": "x86_64"},
    {"token": "arm64", "deb": "arm64", "rpm": "aarch64", "arch": "aarch64",
     "alpine": "aarch64", "xbps": "aarch64", "flatpak": "aarch64"},
    {"token": "x86", "deb": "i386", "rpm": "i686", "arch": "i686",
     "alpine": "x86", "xbps": "i686", "flatpak": "i386"},
    {"token": "arm", "deb": "armhf", "rpm": "armv7hl", "arch": "armv7h",
     "alpine": "armv7", "xbps": "armv7l", "flatpak": "arm"},
    {"token": "riscv64", "deb": "riscv64", "rpm": "riscv64", "arch": "riscv64",
     "alpine": "riscv64", "xbps": "riscv64", "flatpak": "riscv64"},
    {"token": "loongarch64", "deb": "loong64", "rpm": "loongarch64",
     "arch": "loong64", "alpine": "loongarch64", "xbps": "loongarch64",
     "flatpak": "loongarch64"},
]
POCKETMARKETOS_ARCHES = [
    {"token": "aarch64", "engine_token": "arm64", "alpine": "aarch64"},
    {"token": "armv7", "engine_token": "arm", "alpine": "armv7"},
    {"token": "x86_64", "engine_token": "x86_64", "alpine": "x86_64"},
]
DEPS = {
    "deb": "libgtk-3-0 (>= 3.14), libdbus-glib-1-2, libxt6, libasound2, libpulse0",
    "rpm": ["gtk3", "dbus-glib", "libXt", "alsa-lib", "pulseaudio-libs"],
    "arch": ["gtk3", "dbus-glib", "libxt", "alsa-lib", "libpulse"],
    "alpine": ["gtk+3.0", "dbus-glib", "libxt", "alsa-lib", "pulseaudio"],
    "pocketmarketos": ["gtk+3.0", "dbus-glib", "libxt", "alsa-lib",
                       "pulseaudio", "phosh", "libhandy1"],
    "phosh": ["gtk+3.0", "dbus-glib", "libxt", "alsa-lib",
              "pulseaudio", "phosh", "libhandy1"],
    "xbps": ["gtk+3", "dbus-glib", "libXt", "alsa-lib", "pulseaudio"],
    "gentoo": "x11-libs/gtk+:3 dev-libs/dbus-glib x11-libs/libXt media-libs/alsa-lib media-sound/pulseaudio",
}

LAUNCHER = """#!/bin/sh
if [ "${1:-}" = "--baccus-version" ]; then
  echo "Baccus 1.0"
  exit 0
fi
SELF=$0
if command -v readlink >/dev/null 2>&1; then
  RESOLVED=$(readlink -f "$0" 2>/dev/null || echo "$0")
  SELF=$RESOLVED
fi
SELF_DIR=$(CDPATH= cd -- "$(dirname -- "$SELF")" && pwd)
ENGINE_DIR=""
ENGINE_BIN=""
for CANDIDATE in "${BACCUS_ENGINE_DIR:-}" "$SELF_DIR/../lib/baccus" "/usr/lib/baccus" "/usr/local/lib/baccus" "/opt/baccus/lib/baccus"; do
  if [ -n "$CANDIDATE" ] && [ -d "$CANDIDATE" ]; then
    for NAME in baccus firefox Baccus; do
      if [ -x "$CANDIDATE/$NAME" ]; then
        ENGINE_DIR=$CANDIDATE
        ENGINE_BIN=$CANDIDATE/$NAME
        break 2
      fi
    done
  fi
done
if [ "${1:-}" = "--baccus-engine-status" ]; then
  if [ -n "$ENGINE_BIN" ]; then
    echo "$ENGINE_BIN"
    exit 0
  fi
  echo "none"
  exit 1
fi
if [ -z "$ENGINE_BIN" ]; then
  echo "baccus: engine binary not found in $SELF_DIR/../lib/baccus or /usr/lib/baccus" >&2
  echo "baccus: place the Gecko 162.0 dist/bin contents in that directory, or set BACCUS_ENGINE_DIR" >&2
  exit 1
fi
PROFILE_TEMPLATE=""
for CANDIDATE in "$SELF_DIR/../share/baccus/profile" "/usr/share/baccus/profile" "/usr/local/share/baccus/profile" "/opt/baccus/share/baccus/profile"; do
  if [ -d "$CANDIDATE" ]; then
    PROFILE_TEMPLATE=$CANDIDATE
    break
  fi
done
DATA_HOME=${XDG_DATA_HOME:-"$HOME/.local/share"}
PROFILE_DIR=${BACCUS_PROFILE:-"$DATA_HOME/baccus/profile"}
if [ ! -d "$PROFILE_DIR" ] && [ -n "$PROFILE_TEMPLATE" ]; then
  mkdir -p "$(dirname -- "$PROFILE_DIR")"
  cp -R "$PROFILE_TEMPLATE" "$PROFILE_DIR"
fi
if [ -n "$PROFILE_TEMPLATE" ] && [ -d "$PROFILE_DIR" ]; then
  mkdir -p "$PROFILE_DIR/extensions"
  for XPI in "$PROFILE_TEMPLATE"/extensions/*.xpi; do
    if [ -f "$XPI" ] && [ ! -f "$PROFILE_DIR/extensions/$(basename -- "$XPI")" ]; then
      cp "$XPI" "$PROFILE_DIR/extensions/"
    fi
  done
fi
export BACCUS_PROFILE="$PROFILE_DIR"
exec "$ENGINE_BIN" -profile "$PROFILE_DIR" --class Baccus "$@"
"""

DESKTOP = """[Desktop Entry]
Type=Application
Name=Baccus
GenericName=Web Browser
Comment=Baccus web browser
Exec=baccus %u
Icon=baccus
Terminal=false
Categories=Network;WebBrowser;
MimeType=text/html;text/xml;application/xhtml+xml;x-scheme-handler/http;x-scheme-handler/https;
StartupWMClass=Baccus
StartupNotify=true
"""

DESKTOP_MOBILE = """[Desktop Entry]
Type=Application
Name=Baccus
GenericName=Web Browser
Comment=Baccus web browser
Exec=baccus %u
Icon=baccus
Terminal=false
Categories=Network;WebBrowser;Mobile;
MimeType=text/html;text/xml;application/xhtml+xml;x-scheme-handler/http;x-scheme-handler/https;
StartupWMClass=Baccus
StartupNotify=true
X-Purism-FormFactor=Workstation;Mobile;
X-Phosh-Adaptive=true
X-GNOME-UsesNotifications=true
"""

LAUNCHER_MOBILE = LAUNCHER.replace(
    'export BACCUS_PROFILE="$PROFILE_DIR"',
    'export BACCUS_PROFILE="$PROFILE_DIR"\n'
    'export MOZ_ENABLE_WAYLAND=${MOZ_ENABLE_WAYLAND:-1}\n'
    'export GDK_BACKEND=${GDK_BACKEND:-wayland}\n'
    'export MOZ_USE_XINPUT2=${MOZ_USE_XINPUT2:-1}\n'
    'export BACCUS_FORM_FACTOR=${BACCUS_FORM_FACTOR:-mobile}\n'
    'export BACCUS_TOUCH=${BACCUS_TOUCH:-1}')

METAINFO = """<?xml version="1.0" encoding="UTF-8"?>
<component type="desktop-application">
  <id>app.kyrokage-ame.Baccus</id>
  <name>Baccus</name>
  <summary>Baccus web browser</summary>
  <description>
    <p>Baccus 1.0 web browser. Gecko 162.0 engine with Baccus patches including sm-nojit, Baccus profile, and Baccus desktop extension.</p>
  </description>
  <launchable type="desktop-id">app.kyrokage-ame.Baccus.desktop</launchable>
  <url type="homepage">https://github.com/kyrokage-ame/Baccus</url>
  <provides>
    <binary>baccus</binary>
  </provides>
  <content_rating type="oars-1.1"/>
  <releases>
    <release version="1.0" date="2026-12-15"/>
  </releases>
</component>
"""

COPYRIGHT = """Baccus 1.0
https://github.com/kyrokage-ame/Baccus

Gecko/Firefox: MPL-2.0. Corresponding source: Mozilla Firefox 162.0
source and patches/gecko/ in the Baccus source repository. Firefox
name and logo trademarks are not granted.

sm-nojit is an original work by the Baccus author, previously
unpublished. The original targets Firefox ESR 153.9 and the port
targets Gecko 162.0; both are kept distinct in the source repository.
"""

MANPAGE = """.TH BACCUS 1 "2026-12-15" "Baccus 1.0" "User Commands"
.SH NAME
baccus \\- Baccus web browser
.SH SYNOPSIS
.B baccus
[\\fIoptions\\fR] [\\fIurl\\fR]
.SH DESCRIPTION
Baccus 1.0 web browser. Gecko 162.0 engine with Baccus patches
including sm-nojit, Baccus profile, and Baccus desktop extension.
The launcher starts the engine binary from the package engine
directory with the Baccus profile.
.SH OPTIONS
.TP
.B --baccus-version
Print the Baccus version and exit.
.TP
.B --baccus-engine-status
Print the engine binary path, or none, and exit.
.SH ENVIRONMENT
.TP
.B BACCUS_ENGINE_DIR
Directory containing the engine binary.
.TP
.B BACCUS_PROFILE
Profile directory. Default: $XDG_DATA_HOME/baccus/profile or
~/.local/share/baccus/profile.
.SH FILES
.TP
.I /usr/lib/baccus/
Engine directory.
.TP
.I /usr/share/baccus/profile/
Profile template.
"""


METAINFO_MOBILE = METAINFO.replace(
    "  <content_rating",
    "  <supports>\n    <control>touch</control>\n    <control>pointing</control>\n    <control>keyboard</control>\n  </supports>\n  <content_rating")

PHOSH_WRAPPER = """#!/bin/sh
export MOZ_ENABLE_WAYLAND=1
export GDK_BACKEND=wayland
export MOZ_USE_XINPUT2=1
SELF=$0
if command -v readlink >/dev/null 2>&1; then
  SELF=$(readlink -f "$0" 2>/dev/null || echo "$0")
fi
SELF_DIR=$(CDPATH= cd -- "$(dirname -- "$SELF")" && pwd)
if [ -x "$SELF_DIR/baccus" ]; then
  exec "$SELF_DIR/baccus" "$@"
fi
exec baccus "$@"
"""

MOBILE_PREFS = """
user_pref("dom.w3c_touch_events.enabled", 1);
user_pref("apz.allow_zooming", true);
user_pref("apz.popups_hidden_on_scroll", true);
user_pref("browser.gesture.pinch.in", "cmd_fullZoomReduce");
user_pref("browser.gesture.pinch.out", "cmd_fullZoomEnlarge");
user_pref("layout.css.devPixelsPerPx", "-1.0");
user_pref("widget.wayland.fractional-scale.enabled", true);
user_pref("browser.uidensity", 2);
user_pref("browser.compactmode.show", true);
user_pref("ui.prefersReducedMotion", 0);
"""

POSTINST = """#!/bin/sh
set -e
if command -v gtk-update-icon-cache >/dev/null 2>&1; then
  gtk-update-icon-cache -q -t -f /usr/share/icons/hicolor || true
fi
if command -v update-desktop-database >/dev/null 2>&1; then
  update-desktop-database -q /usr/share/applications || true
fi
exit 0
"""


def sha256(data):
    return hashlib.sha256(data).hexdigest()


def engine_status(engine_files):
    if engine_files:
        lines = ["engine: included", "engine-files: %d" % len(engine_files)]
        lines += ["%s %d" % (name, size) for name, size in engine_files]
    else:
        lines = ["engine: not included",
                 "engine-directory: usr/lib/baccus/",
                 "engine-binary-names: baccus, firefox, Baccus"]
    lines += ["gecko: 162.0",
              "patches: Baccus patches including sm-nojit",
              "version: 1.0"]
    return ("\n".join(lines) + "\n").encode()


def collect_payload(repo, engine_dir, mobile=False, pocket=False):
    files = {}
    def add(path, data, mode=0o644):
        files[path] = (data, mode)
    launcher = LAUNCHER_MOBILE if mobile else LAUNCHER
    if mobile:
        form = "pocketmarketos" if pocket else "phosh"
        launcher = launcher.replace(
            "BACCUS_FORM_FACTOR:-mobile",
            "BACCUS_FORM_FACTOR:-" + form)
    add("usr/bin/baccus", launcher.encode(), 0o755)
    engine_files = []
    if engine_dir:
        root = Path(engine_dir)
        for item in sorted(root.rglob("*")):
            if item.is_file():
                rel = item.relative_to(root).as_posix()
                mode = 0o755 if os.access(item, os.X_OK) else 0o644
                data = item.read_bytes()
                add("usr/lib/baccus/" + rel, data, mode)
                engine_files.append((rel, len(data)))
    status = engine_status(engine_files)
    add("usr/lib/baccus/ENGINE-STATUS.txt", status)
    add("usr/share/doc/baccus/ENGINE-STATUS.txt", status)
    add("usr/share/doc/baccus/copyright", COPYRIGHT.encode())
    profile = repo / "profile"
    for item in sorted(profile.rglob("*")):
        if item.is_file():
            rel = item.relative_to(profile).as_posix()
            add("usr/share/baccus/profile/" + rel, item.read_bytes())
    add("usr/share/applications/%s.desktop" % APP_ID,
        (DESKTOP_MOBILE if mobile else DESKTOP).encode())
    add("usr/share/metainfo/%s.metainfo.xml" % APP_ID,
        (METAINFO_MOBILE if mobile else METAINFO).encode())
    if mobile:
        add("usr/bin/baccus-phosh", PHOSH_WRAPPER.encode(), 0o755)
        user_js = "usr/share/baccus/profile/user.js"
        if user_js in files:
            data, mode = files[user_js]
            files[user_js] = (data + MOBILE_PREFS.encode(), mode)
    add("usr/share/man/man1/baccus.1", MANPAGE.encode())
    icons = repo / "icons" / "linux" / "hicolor"
    for size in ("32x32", "48x48", "64x64", "128x128", "256x256"):
        icon = icons / size / "apps" / "baccus.png"
        if icon.is_file():
            add("usr/share/icons/hicolor/%s/apps/baccus.png" % size,
                icon.read_bytes())
    return files, engine_files


def with_dirs(files):
    dirs = set()
    for path in files:
        parts = path.split("/")[:-1]
        for i in range(1, len(parts) + 1):
            dirs.add("/".join(parts[:i]))
    return sorted(dirs)


def tar_bytes(files, prefix="", extra=None):
    buf = io.BytesIO()
    with tarfile.open(fileobj=buf, mode="w", format=tarfile.PAX_FORMAT) as tar:
        entries = {}
        if extra:
            entries.update(extra)
        for path, value in files.items():
            entries[prefix + path] = value
        for directory in with_dirs(entries):
            info = tarfile.TarInfo(directory + "/")
            info.type = tarfile.DIRTYPE
            info.mode = 0o755
            info.mtime = EPOCH
            info.uname = "root"
            info.gname = "root"
            tar.addfile(info)
        for path in sorted(entries):
            data, mode = entries[path]
            info = tarfile.TarInfo(path)
            info.size = len(data)
            info.mode = mode
            info.mtime = EPOCH
            info.uname = "root"
            info.gname = "root"
            tar.addfile(info, io.BytesIO(data))
    return buf.getvalue()


def gz(data):
    buf = io.BytesIO()
    with gzip.GzipFile(filename="", mode="wb", fileobj=buf,
                       mtime=EPOCH, compresslevel=9) as out:
        out.write(data)
    return buf.getvalue()


def xz(data):
    return lzma.compress(data, preset=6)


def zstd(data):
    proc = subprocess.run(["zstd", "-q", "-10", "-c"], input=data,
                          stdout=subprocess.PIPE, check=True)
    return proc.stdout


def zip_bytes(files, prefix=""):
    buf = io.BytesIO()
    with zipfile.ZipFile(buf, "w", zipfile.ZIP_DEFLATED) as archive:
        for directory in with_dirs({prefix + p: v for p, v in files.items()}):
            info = zipfile.ZipInfo(directory + "/", (2026, 12, 15, 0, 0, 0))
            info.external_attr = 0o755 << 16
            archive.writestr(info, b"")
        for path in sorted(files):
            data, mode = files[path]
            info = zipfile.ZipInfo(prefix + path, (2026, 12, 15, 0, 0, 0))
            info.external_attr = mode << 16
            info.compress_type = zipfile.ZIP_DEFLATED
            archive.writestr(info, data)
    return buf.getvalue()


def build_deb(files, arch, pkgname="baccus", recommends=None, provides=None, conflicts=None):
    installed = sum(len(data) for data, _ in files.values()) // 1024 + 1
    extra = ""
    if recommends:
        extra += "Recommends: %s\n" % recommends
    if provides:
        extra += "Provides: %s\n" % provides
    if conflicts:
        extra += "Conflicts: %s\n" % conflicts
    control = (
        "Package: " + pkgname + "\n"
        "Version: 1.0-1\n"
        "Section: web\n"
        "Priority: optional\n"
        "Architecture: %s\n"
        "Maintainer: kyrokage-ame\n"
        "Depends: %s\n"
        + extra +
        "Installed-Size: %d\n"
        "Homepage: %s\n"
        "Description: %s\n"
        " %s\n"
    ) % (arch["deb"], DEPS["deb"], installed, HOMEPAGE, SUMMARY, DESCRIPTION)
    md5sums = "".join("%s  %s\n" % (hashlib.md5(data).hexdigest(), path)
                      for path, (data, _) in sorted(files.items()))
    control_files = {
        "control": (control.encode(), 0o644),
        "md5sums": (md5sums.encode(), 0o644),
        "postinst": (POSTINST.encode(), 0o755),
        "postrm": (POSTINST.encode(), 0o755),
    }
    members = [("debian-binary", b"2.0\n"),
               ("control.tar.gz", gz(tar_bytes(control_files, prefix="./"))),
               ("data.tar.xz", xz(tar_bytes(files, prefix="./")))]
    out = io.BytesIO()
    out.write(b"!<arch>\n")
    for name, data in members:
        header = "%-16s%-12d%-6d%-6d%-8o%-10d`\n" % (
            name + "/", EPOCH, 0, 0, 0o100644, len(data))
        out.write(header.encode())
        out.write(data)
        if len(data) % 2:
            out.write(b"\n")
    return out.getvalue()


RPM_TYPES = {"char": 1, "int8": 2, "int16": 3, "int32": 4, "int64": 5,
             "string": 6, "bin": 7, "string_array": 8, "i18n": 9}
RPM_ALIGN = {2: 1, 3: 2, 4: 4, 5: 8}


def rpm_header(entries):
    store = io.BytesIO()
    index = []
    for tag, kind, value in entries:
        align = RPM_ALIGN.get(RPM_TYPES[kind], 1)
        while store.tell() % align:
            store.write(b"\x00")
        offset = store.tell()
        if kind in ("string", "i18n"):
            raw = value.encode() + b"\x00"
            count = 1
        elif kind == "string_array":
            raw = b"".join(item.encode() + b"\x00" for item in value)
            count = len(value)
        elif kind == "bin":
            raw = value
            count = len(value)
        elif kind == "int8":
            raw = struct.pack(">%dB" % len(value), *value)
            count = len(value)
        elif kind == "int16":
            raw = struct.pack(">%dH" % len(value), *value)
            count = len(value)
        elif kind == "int32":
            raw = struct.pack(">%dI" % len(value), *value)
            count = len(value)
        elif kind == "int64":
            raw = struct.pack(">%dQ" % len(value), *value)
            count = len(value)
        else:
            raise ValueError(kind)
        store.write(raw)
        index.append((tag, RPM_TYPES[kind], offset, count))
    store_bytes = store.getvalue()
    immutable_offset = len(store_bytes)
    immutable = struct.pack(">IIII", 63, 7, -16 & 0xFFFFFFFF, 16)
    total_entries = len(index) + 1
    header = struct.pack(">I", 0x8EADE801) + b"\x00\x00\x00\x00"
    header += struct.pack(">II", total_entries, immutable_offset + 16)
    header += immutable
    for tag, kind, offset, count in index:
        header += struct.pack(">IIII", tag, kind, offset, count)
    return header + store_bytes + immutable


def cpio_newc(files):
    out = io.BytesIO()
    inode = 1
    entries = []
    for directory in with_dirs(files):
        entries.append(("./" + directory, b"", 0o40755))
    for path in sorted(files):
        data, mode = files[path]
        entries.append(("./" + path, data, 0o100000 | mode))
    entries.append(("TRAILER!!!", b"", 0))
    for name, data, mode in entries:
        name_bytes = name.encode() + b"\x00"
        fields = [inode, mode, 0, 0, 2 if mode & 0o40000 else 1,
                  EPOCH, len(data), 0, 0, 0, 0, len(name_bytes), 0]
        out.write(b"070701")
        for field in fields:
            out.write(("%08x" % field).encode())
        out.write(name_bytes)
        while out.tell() % 4:
            out.write(b"\x00")
        out.write(data)
        while out.tell() % 4:
            out.write(b"\x00")
        inode += 1
    while out.tell() % 512:
        out.write(b"\x00")
    return out.getvalue()


def build_rpm(files, arch):
    payload = gz(cpio_newc(files))
    dirs = with_dirs(files)
    dirnames = []
    basenames = []
    dirindexes = []
    modes = []
    sizes = []
    mtimes = []
    digests = []
    flags = []
    all_entries = [(d, None) for d in dirs]
    all_entries += [(p, files[p]) for p in sorted(files)]
    for path, value in all_entries:
        full = "/" + path
        parent, _, base = full.rpartition("/")
        parent += "/"
        if parent not in dirnames:
            dirnames.append(parent)
        dirindexes.append(dirnames.index(parent))
        basenames.append(base)
        if value is None:
            modes.append(0o40755)
            sizes.append(0)
            digests.append("")
        else:
            data, mode = value
            modes.append(0o100000 | mode)
            sizes.append(len(data))
            digests.append(sha256(data))
        mtimes.append(EPOCH)
        flags.append(0)
    count = len(all_entries)
    requires = DEPS["rpm"] + ["/bin/sh"]
    main_entries = [
        (1000, "string", "baccus"),
        (1001, "string", VERSION),
        (1002, "string", "1"),
        (1004, "i18n", SUMMARY),
        (1005, "i18n", DESCRIPTION),
        (1006, "int32", [EPOCH]),
        (1007, "string", "baccus-build"),
        (1009, "int32", [sum(sizes)]),
        (1011, "string", "kyrokage-ame"),
        (1014, "string", "MPL-2.0"),
        (1015, "string", "kyrokage-ame"),
        (1016, "string", "Applications/Internet"),
        (1020, "string", HOMEPAGE),
        (1021, "string", "linux"),
        (1022, "string", arch["rpm"]),
        (1024, "string", POSTINST),
        (1026, "string", POSTINST),
        (1028, "int32", sizes),
        (1029, "int8", [0] * count),
        (1030, "int16", modes),
        (1033, "int16", [0] * count),
        (1034, "int32", mtimes),
        (1035, "string_array", digests),
        (1036, "string_array", [""] * count),
        (1037, "int32", flags),
        (1039, "string_array", ["root"] * count),
        (1040, "string_array", ["root"] * count),
        (1045, "int32", [0] * count),
        (1046, "int32", [len(cpio_newc(files))]),
        (1047, "string_array", ["baccus"]),
        (1048, "int32", [0] * len(requires)),
        (1049, "string_array", requires),
        (1050, "string_array", [""] * len(requires)),
        (1081, "string", "/bin/sh"),
        (1083, "string", "/bin/sh"),
        (1112, "int32", [8]),
        (1113, "string_array", ["1.0-1"]),
        (1116, "int32", dirindexes),
        (1117, "string_array", basenames),
        (1118, "string_array", dirnames),
        (1124, "string", "cpio"),
        (1125, "string", "gzip"),
        (1126, "string", "9"),
        (5011, "int32", [8]),
    ]
    main_header = rpm_header(main_entries)
    sig_entries = [
        (1000, "int32", [len(main_header) + len(payload)]),
        (1004, "bin", hashlib.md5(main_header + payload).digest()),
        (269, "string", hashlib.sha1(main_header).hexdigest()),
        (273, "string", sha256(main_header)),
    ]
    sig_header = rpm_header(sig_entries)
    sig_header += b"\x00" * ((8 - len(sig_header) % 8) % 8)
    lead = struct.pack(">I", 0xEDABEEDB) + bytes([3, 0])
    lead += struct.pack(">HH", 0, 1)
    lead += b"baccus-1.0-1".ljust(66, b"\x00")
    lead += struct.pack(">HH", 1, 5) + b"\x00" * 16
    return lead + sig_header + main_header + payload


def build_arch(files, arch):
    size = sum(len(data) for data, _ in files.values())
    pkginfo = (
        "pkgname = baccus\n"
        "pkgbase = baccus\n"
        "pkgver = 1.0-1\n"
        "pkgdesc = %s\n"
        "url = %s\n"
        "builddate = %d\n"
        "packager = kyrokage-ame\n"
        "size = %d\n"
        "arch = %s\n"
        "license = MPL-2.0\n"
    ) % (SUMMARY, HOMEPAGE, EPOCH, size, arch["arch"])
    for dep in DEPS["arch"]:
        pkginfo += "depend = %s\n" % dep
    buildinfo = (
        "format = 2\n"
        "pkgname = baccus\n"
        "pkgbase = baccus\n"
        "pkgver = 1.0-1\n"
        "pkgarch = %s\n"
        "builddate = %d\n"
    ) % (arch["arch"], EPOCH)
    mtree_lines = ["#mtree"]
    for directory in with_dirs(files):
        mtree_lines.append("/%s type=dir uid=0 gid=0 mode=755 time=%d.0"
                           % (directory, EPOCH))
    for path in sorted(files):
        data, mode = files[path]
        mtree_lines.append("/%s type=file uid=0 gid=0 mode=%o size=%d "
                           "time=%d.0 sha256digest=%s"
                           % (path, mode, len(data), EPOCH, sha256(data)))
    extra = {".PKGINFO": (pkginfo.encode(), 0o644),
             ".BUILDINFO": (buildinfo.encode(), 0o644),
             ".MTREE": (gz(("\n".join(mtree_lines) + "\n").encode()), 0o644)}
    return zstd(tar_bytes(files, extra=extra))


def build_alpine(files, arch, pkgname="baccus", deps=None, provides=None):
    data_tar = gz(tar_bytes(files))
    size = sum(len(data) for data, _ in files.values())
    pkginfo = (
        "pkgname = " + pkgname + "\n"
        "pkgver = 1.0-r0\n"
        "pkgdesc = %s\n"
        "url = %s\n"
        "builddate = %d\n"
        "packager = kyrokage-ame\n"
        "size = %d\n"
        "arch = %s\n"
        "origin = baccus\n"
        "license = MPL-2.0\n"
        "depends = %s\n"
        + ("provides = %s\n" % provides if provides else "")
        + "datahash = %s\n"
    ) % (SUMMARY, HOMEPAGE, EPOCH, size, arch["alpine"],
         " ".join(deps or DEPS["alpine"]), sha256(data_tar))
    control_tar = gz(tar_bytes({".PKGINFO": (pkginfo.encode(), 0o644)}))
    return control_tar + data_tar


def build_xbps(files, arch):
    deps = "".join("<string>%s&gt;=0</string>\n" % dep for dep in DEPS["xbps"])
    props = (
        "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n"
        "<plist version=\"1.0\">\n<dict>\n"
        "<key>architecture</key>\n<string>%s</string>\n"
        "<key>build-options</key>\n<string></string>\n"
        "<key>filename-sha256</key>\n<string></string>\n"
        "<key>homepage</key>\n<string>%s</string>\n"
        "<key>installed_size</key>\n<integer>%d</integer>\n"
        "<key>license</key>\n<string>MPL-2.0</string>\n"
        "<key>maintainer</key>\n<string>kyrokage-ame</string>\n"
        "<key>pkgname</key>\n<string>baccus</string>\n"
        "<key>pkgver</key>\n<string>baccus-1.0_1</string>\n"
        "<key>run_depends</key>\n<array>\n%s</array>\n"
        "<key>short_desc</key>\n<string>%s</string>\n"
        "<key>version</key>\n<string>1.0_1</string>\n"
        "</dict>\n</plist>\n"
    ) % (arch["xbps"], HOMEPAGE,
         sum(len(data) for data, _ in files.values()), deps, SUMMARY)
    file_entries = ""
    for path in sorted(files):
        data, _ = files[path]
        file_entries += (
            "<dict>\n<key>file</key>\n<string>./%s</string>\n"
            "<key>mtime</key>\n<integer>%d</integer>\n"
            "<key>sha256</key>\n<string>%s</string>\n</dict>\n"
        ) % (path, EPOCH, sha256(data))
    dir_entries = ""
    for directory in with_dirs(files):
        dir_entries += ("<dict>\n<key>file</key>\n<string>./%s</string>\n"
                        "</dict>\n" % directory)
    files_plist = (
        "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n"
        "<plist version=\"1.0\">\n<dict>\n"
        "<key>dirs</key>\n<array>\n%s</array>\n"
        "<key>files</key>\n<array>\n%s</array>\n"
        "<key>links</key>\n<array>\n</array>\n"
        "</dict>\n</plist>\n"
    ) % (dir_entries, file_entries)
    extra = {"props.plist": (props.encode(), 0o644),
             "files.plist": (files_plist.encode(), 0o644)}
    return zstd(tar_bytes(files, prefix="./", extra={"./" + k: v
                                                      for k, v in extra.items()}))


def build_eopkg(files, arch):
    size = sum(len(data) for data, _ in files.values())
    deps = "".join("<Dependency>baccus-deps</Dependency>\n")
    metadata = (
        "<PISI>\n<Package>\n<Name>baccus</Name>\n"
        "<Summary xml:lang=\"en\">%s</Summary>\n"
        "<Description xml:lang=\"en\">%s</Description>\n"
        "<PartOf>network.web</PartOf>\n"
        "<License>MPL-2.0</License>\n"
        "<Architecture>%s</Architecture>\n"
        "<InstalledSize>%d</InstalledSize>\n"
        "<History><Update release=\"1\"><Date>2026-12-15</Date>"
        "<Version>1.0</Version></Update></History>\n"
        "</Package>\n</PISI>\n"
    ) % (SUMMARY, DESCRIPTION, arch["rpm"], size)
    file_rows = ""
    for path in sorted(files):
        data, mode = files[path]
        file_rows += ("<File><Path>%s</Path><Type>executable</Type>"
                      "<Size>%d</Size><Uid>0</Uid><Gid>0</Gid>"
                      "<Mode>%o</Mode><Hash>%s</Hash></File>\n"
                      % (path, len(data), mode, hashlib.sha1(data).hexdigest()))
    files_xml = "<PISI>\n<Files>\n%s</Files>\n</PISI>\n" % file_rows
    members = {"metadata.xml": (metadata.encode(), 0o644),
               "files.xml": (files_xml.encode(), 0o644),
               "install.tar.xz": (xz(tar_bytes(files)), 0o644)}
    return zip_bytes(members)


def build_slack(files, arch):
    desc = ("baccus: baccus (%s)\n"
            "baccus:\n"
            "baccus: %s\n"
            "baccus:\n"
            "baccus: Homepage: %s\n"
            "baccus: License: MPL-2.0\n"
            "baccus:\n"
            "baccus:\n"
            "baccus:\n"
            "baccus:\n"
            "baccus:\n") % (SUMMARY, DESCRIPTION, HOMEPAGE)
    doinst = ("#!/bin/sh\n"
              "if [ -x /usr/bin/gtk-update-icon-cache ]; then\n"
              "  /usr/bin/gtk-update-icon-cache -q -t -f /usr/share/icons/hicolor 2>/dev/null || true\n"
              "fi\n"
              "if [ -x /usr/bin/update-desktop-database ]; then\n"
              "  /usr/bin/update-desktop-database -q /usr/share/applications 2>/dev/null || true\n"
              "fi\n")
    extra = {"install/slack-desc": (desc.encode(), 0o644),
             "install/doinst.sh": (doinst.encode(), 0o755)}
    return xz(tar_bytes(files, extra=extra))


def generic_files(files):
    out = {}
    for path, value in files.items():
        if path.startswith("usr/"):
            out[path[4:]] = value
        else:
            out[path] = value
    return out


def build_run(files, arch):
    payload = gz(tar_bytes(generic_files(files), prefix="baccus-1.0/"))
    header = (
        "#!/bin/sh\n"
        "set -e\n"
        "TARGET=${BACCUS_RUN_DIR:-\"./baccus-1.0\"}\n"
        "mkdir -p \"$TARGET\"\n"
        "ARCHIVE_LINE=$(awk '/^__BACCUS_ARCHIVE__$/ {print NR + 1; exit 0}' \"$0\")\n"
        "tail -n +\"$ARCHIVE_LINE\" \"$0\" | tar -xz -C \"$TARGET\" --strip-components=1\n"
        "exec \"$TARGET/bin/baccus\" \"$@\"\n"
        "__BACCUS_ARCHIVE__\n"
    ).encode()
    return header + payload


def recipes(tar_xz_sha):
    out = {}
    sources = []
    for arch in ARCHES:
        sources.append({
            "type": "file",
            "path": "Baccus-v1.0-tar-xz-%s.tar.xz" % arch["token"],
            "sha256": tar_xz_sha[arch["token"]],
            "only-arches": [arch["flatpak"]],
            "dest-filename": "baccus.tar.xz",
        })
    flatpak = {
        "app-id": APP_ID,
        "runtime": "org.freedesktop.Platform",
        "runtime-version": "24.08",
        "sdk": "org.freedesktop.Sdk",
        "command": "baccus",
        "finish-args": [
            "--share=ipc", "--share=network", "--socket=fallback-x11",
            "--socket=wayland", "--socket=pulseaudio", "--device=dri",
            "--filesystem=home", "--talk-name=org.freedesktop.Notifications",
        ],
        "modules": [{
            "name": "baccus",
            "buildsystem": "simple",
            "build-commands": [
                "mkdir -p /app/lib /app/share",
                "tar -xf baccus.tar.xz --strip-components=1 -C /app",
                "install -Dm755 /app/bin/baccus /app/bin/baccus",
            ],
            "sources": sources,
        }],
    }
    out["Baccus-v1.0-flatpak-all.json"] = (
        json.dumps(flatpak, indent=2) + "\n").encode()
    snap = """name: baccus
base: core24
version: '1.0'
summary: Baccus web browser
description: |
  Baccus 1.0 web browser. Gecko 162.0 engine with Baccus patches
  including sm-nojit, Baccus profile, and Baccus desktop extension.
grade: stable
confinement: strict
architectures:
  - build-on: [amd64]
    build-for: [amd64]
  - build-on: [arm64]
    build-for: [arm64]
  - build-on: [armhf]
    build-for: [armhf]
  - build-on: [riscv64]
    build-for: [riscv64]
apps:
  baccus:
    command: bin/baccus
    desktop: share/applications/app.kyrokage-ame.Baccus.desktop
    plugs: [home, network, x11, wayland, audio-playback, opengl, desktop, desktop-legacy]
parts:
  baccus:
    plugin: dump
    source: .
    organize:
      'baccus-1.0/bin': bin
      'baccus-1.0/lib': lib
      'baccus-1.0/share': share
"""
    out["Baccus-v1.0-snap-all.yaml"] = snap.encode()
    spec = """Name:           baccus
Version:        1.0
Release:        1%{?dist}
Summary:        Baccus web browser
License:        MPL-2.0
URL:            https://github.com/kyrokage-ame/Baccus
Source0:        Baccus-v1.0-tar-xz-%{_arch}.tar.xz
Requires:       gtk3
Requires:       dbus-glib
Requires:       libXt
Requires:       alsa-lib
Requires:       pulseaudio-libs

%description
Baccus 1.0 web browser. Gecko 162.0 engine with Baccus patches
including sm-nojit, Baccus profile, and Baccus desktop extension.

%prep
%setup -q -n baccus-1.0

%install
mkdir -p %{buildroot}%{_bindir} %{buildroot}%{_libdir} %{buildroot}%{_datadir}
cp -a bin/baccus %{buildroot}%{_bindir}/
cp -a lib/baccus %{buildroot}%{_libdir}/
cp -a share/baccus share/applications share/metainfo share/icons share/man share/doc %{buildroot}%{_datadir}/

%files
%{_bindir}/baccus
%{_libdir}/baccus
%{_datadir}/baccus
%{_datadir}/applications/app.kyrokage-ame.Baccus.desktop
%{_datadir}/metainfo/app.kyrokage-ame.Baccus.metainfo.xml
%{_datadir}/icons/hicolor/*/apps/baccus.png
%{_datadir}/man/man1/baccus.1*
%{_datadir}/doc/baccus

%changelog
* Mon Dec 15 2026 kyrokage-ame - 1.0-1
- Baccus 1.0
"""
    out["Baccus-v1.0-rpm-all.spec"] = spec.encode()
    apkbuild = """pkgname=baccus
pkgver=1.0
pkgrel=0
pkgdesc="Baccus web browser"
url="https://github.com/kyrokage-ame/Baccus"
arch="x86_64 aarch64 x86 armv7 riscv64 loongarch64"
license="MPL-2.0"
depends="gtk+3.0 dbus-glib libxt alsa-lib pulseaudio"
source="Baccus-v1.0-tar-xz-$CARCH.tar.xz"
builddir="$srcdir/baccus-1.0"

package() {
	mkdir -p "$pkgdir/usr/bin" "$pkgdir/usr/lib" "$pkgdir/usr/share"
	cp -a "$builddir/bin/baccus" "$pkgdir/usr/bin/"
	cp -a "$builddir/lib/baccus" "$pkgdir/usr/lib/"
	cp -a "$builddir/share/baccus" "$builddir/share/applications" "$builddir/share/metainfo" "$builddir/share/icons" "$builddir/share/man" "$builddir/share/doc" "$pkgdir/usr/share/"
}
"""
    out["Baccus-v1.0-alpine-all.APKBUILD"] = apkbuild.encode()
    ebuild = """EAPI=8

DESCRIPTION="Baccus web browser"
HOMEPAGE="https://github.com/kyrokage-ame/Baccus"
SRC_URI="Baccus-v1.0-tar-xz-${ARCH}.tar.xz"
LICENSE="MPL-2.0"
SLOT="0"
KEYWORDS="amd64 arm64 x86 arm riscv loong"
RDEPEND="x11-libs/gtk+:3
	dev-libs/dbus-glib
	x11-libs/libXt
	media-libs/alsa-lib
	media-sound/pulseaudio"
S="${WORKDIR}/baccus-1.0"

src_install() {
	dobin bin/baccus
	insinto /usr/lib
	doins -r lib/baccus
	insinto /usr/share
	doins -r share/baccus share/applications share/metainfo share/icons share/man share/doc
	fperms 0755 /usr/bin/baccus
}
"""
    out["Baccus-v1.0-gentoo-all.ebuild"] = ebuild.encode()
    guix = """(define-module (baccus)
  #:use-module (guix packages)
  #:use-module (guix download)
  #:use-module (guix build-system copy)
  #:use-module (gnu packages gtk)
  #:use-module (gnu packages glib)
  #:use-module (gnu packages xorg)
  #:use-module (gnu packages pulseaudio)
  #:use-module ((guix licenses) #:prefix license:))

(define-public baccus
  (package
    (name "baccus")
    (version "1.0")
    (source (local-file "Baccus-v1.0-tar-xz-x86_64.tar.xz"))
    (build-system copy-build-system)
    (arguments
     '(#:install-plan
       '(("baccus-1.0/bin/baccus" "bin/baccus")
         ("baccus-1.0/lib/baccus" "lib/baccus")
         ("baccus-1.0/share" "share"))))
    (inputs (list gtk+ dbus-glib libxt alsa-lib pulseaudio))
    (home-page "https://github.com/kyrokage-ame/Baccus")
    (synopsis "Baccus web browser")
    (description "Baccus 1.0 web browser. Gecko 162.0 engine with Baccus patches including sm-nojit, Baccus profile, and Baccus desktop extension.")
    (license license:mpl2.0)))
"""
    out["Baccus-v1.0-guix-all.scm"] = guix.encode()
    brew = """class Baccus < Formula
  desc "Baccus web browser"
  homepage "https://github.com/kyrokage-ame/Baccus"
  url "Baccus-v1.0-tar-xz-x86_64.tar.xz"
  version "1.0"
  sha256 "%s"
  license "MPL-2.0"

  depends_on "gtk+3"
  depends_on "dbus-glib"
  depends_on "libxt"
  depends_on "alsa-lib"
  depends_on "pulseaudio"

  def install
    bin.install "baccus-1.0/bin/baccus"
    lib.install "baccus-1.0/lib/baccus"
    share.install Dir["baccus-1.0/share/*"]
  end

  test do
    assert_match "Baccus 1.0", shell_output("#{bin}/baccus --baccus-version")
  end
end
""" % tar_xz_sha["x86_64"]
    out["Baccus-v1.0-homebrew-all.rb"] = brew.encode()
    flake = """{
  description = "Baccus 1.0 web browser";
  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-24.11";
  outputs = { self, nixpkgs }:
    let
      systems = [ "x86_64-linux" "aarch64-linux" "i686-linux" "armv7l-linux" "riscv64-linux" "loongarch64-linux" ];
      forAllSystems = nixpkgs.lib.genAttrs systems;
    in {
      packages = forAllSystems (system:
        let pkgs = nixpkgs.legacyPackages.${system};
        in {
          default = pkgs.callPackage ./package.nix { };
          baccus = pkgs.callPackage ./package.nix { };
        });
    };
}
"""
    package_nix = """{ lib, stdenv, gtk3, dbus-glib, libXt, alsa-lib, libpulseaudio, autoPatchelfHook }:

stdenv.mkDerivation {
  pname = "baccus";
  version = "1.0";
  src = ./Baccus-v1.0-tar-xz-x86_64.tar.xz;
  nativeBuildInputs = [ autoPatchelfHook ];
  buildInputs = [ gtk3 dbus-glib libXt alsa-lib libpulseaudio ];
  installPhase = ''
    mkdir -p $out/bin $out/lib $out/share
    cp -a baccus-1.0/bin/baccus $out/bin/
    cp -a baccus-1.0/lib/baccus $out/lib/
    cp -a baccus-1.0/share/* $out/share/
  '';
  meta = {
    description = "Baccus web browser";
    homepage = "https://github.com/kyrokage-ame/Baccus";
    license = lib.licenses.mpl20;
    platforms = lib.platforms.linux;
    mainProgram = "baccus";
  };
}
"""
    nix_files = {"flake.nix": (flake.encode(), 0o644),
                 "package.nix": (package_nix.encode(), 0o644)}
    out["Baccus-v1.0-nix-all.tar.xz"] = xz(tar_bytes(nix_files,
                                                     prefix="baccus-nix/"))
    for label, fname, arch_list, source in (
            ("PocketMarketOS", "Baccus-v1.0-PocketMarketOS-all.APKBUILD",
             "aarch64 armv7 x86_64",
             "Baccus-v1.0-PocketMarketOS-$CARCH.tar.xz"),
            ("phosh", "Baccus-v1.0-phosh-all.APKBUILD",
             "x86_64 aarch64 x86 armv7 riscv64 loongarch64",
             "Baccus-v1.0-phosh-tar-xz-$CARCH.tar.xz")):
        out[fname] = ("""pkgname=baccus
pkgver=1.0
pkgrel=0
pkgdesc="Baccus web browser"
url="https://github.com/kyrokage-ame/Baccus"
arch="__ARCH_LIST__"
license="MPL-2.0"
depends="gtk+3.0 dbus-glib libxt alsa-lib pulseaudio phosh libhandy1"
source="__SOURCE__"
builddir="$srcdir/baccus-1.0"

package() {
\tmkdir -p "$pkgdir/usr/bin" "$pkgdir/usr/lib" "$pkgdir/usr/share"
\tcp -a "$builddir/bin/baccus" "$pkgdir/usr/bin/"
\tcp -a "$builddir/lib/baccus" "$pkgdir/usr/lib/"
\tcp -a "$builddir/share/baccus" "$builddir/share/applications" "$builddir/share/metainfo" "$builddir/share/icons" "$builddir/share/man" "$builddir/share/doc" "$pkgdir/usr/share/"
}
""").replace("__ARCH_LIST__", arch_list).replace(
            "__SOURCE__", source).encode()
    return out


def appdir(files):
    generic = generic_files(files)
    app_run = ("#!/bin/sh\n"
               "SELF=$(readlink -f \"$0\")\n"
               "APPDIR=$(dirname -- \"$SELF\")\n"
               "export BACCUS_ENGINE_DIR=\"$APPDIR/usr/lib/baccus\"\n"
               "exec \"$APPDIR/usr/bin/baccus\" \"$@\"\n")
    entries = {"AppRun": (app_run.encode(), 0o755),
               "baccus.desktop": (DESKTOP.encode(), 0o644)}
    icon = files.get("usr/share/icons/hicolor/256x256/apps/baccus.png")
    if icon:
        entries["baccus.png"] = icon
        entries[".DirIcon"] = icon
    for path, value in files.items():
        entries[path] = value
    return xz(tar_bytes(entries, prefix="Baccus.AppDir/"))


def readme_text():
    return """Baccus 1.0 Linux packages

Files: MANIFEST.txt lists every file in this archive with size and
sha256. SHA256SUMS contains the same hashes in sha256sum format.

Install:
  deb:      sudo apt install ./Baccus-v1.0-deb-x86_64.deb
  rpm:      sudo dnf install ./Baccus-v1.0-rpm-x86_64.rpm
  arch:     sudo pacman -U Baccus-v1.0-arch-x86_64.pkg.tar.zst
  alpine:   sudo apk add --allow-untrusted Baccus-v1.0-alpine-x86_64.apk
  xbps:     sudo xbps-install --repository=. baccus
  eopkg:    sudo eopkg install Baccus-v1.0-eopkg-x86_64.eopkg
  slackware: sudo installpkg Baccus-v1.0-slackware-x86_64.txz
  tar:      tar -xf Baccus-v1.0-tar-xz-x86_64.tar.xz && ./baccus-1.0/bin/baccus
  portable: unzip Baccus-v1.0-portable-x86_64.zip && ./baccus-1.0/bin/baccus
  run:      chmod +x Baccus-v1.0-run-x86_64.run && ./Baccus-v1.0-run-x86_64.run
Replace x86_64 with the target architecture token: x86_64, arm64,
x86, arm, riscv64, loongarch64.

Phosh:
  deb:      sudo apt install ./Baccus-v1.0-phosh-deb-arm64.deb
  apk:      sudo apk add --allow-untrusted Baccus-v1.0-phosh-apk-arm64.apk
  tar:      tar -xf Baccus-v1.0-phosh-tar-xz-aarch64.tar.xz
  Architecture tokens: x86_64, arm64, x86, arm, riscv64,
  loongarch64 for deb and apk; x86_64, aarch64, x86, armv7, riscv64,
  loongarch64 for tar. The Phosh packages install baccus-phosh, a
  Wayland launcher, touch and adaptive profile preferences, and a
  desktop entry with X-Purism-FormFactor=Workstation;Mobile;
postmarketOS:
  apk:      sudo apk add --allow-untrusted Baccus-v1.0-PocketMarketOS-aarch64.apk
  tar:      tar -xf Baccus-v1.0-PocketMarketOS-aarch64.tar.xz
  Architecture names: aarch64, armv7, x86_64.

Engine directory: usr/lib/baccus/ in system packages, lib/baccus/ in
tar, portable, and run packages. The launcher runs baccus, firefox,
or Baccus from that directory, or from BACCUS_ENGINE_DIR when set.
ENGINE-STATUS.txt in the package records the engine contents.

Profile: the launcher copies share/baccus/profile to
$XDG_DATA_HOME/baccus/profile or ~/.local/share/baccus/profile on
first start. BACCUS_PROFILE overrides the profile directory.

Commands:
  baccus --baccus-version
  baccus --baccus-engine-status

Rebuild: scripts/build_linux_packages.sh in the Baccus source
repository. Engine contents are added per architecture with
--engine-dir TOKEN=PATH, where PATH is a Gecko 162.0 dist/bin
directory built from source with Baccus patches including sm-nojit.

License: Gecko/Firefox MPL-2.0. Source: Mozilla Firefox 162.0 source
and patches/gecko/ in https://github.com/kyrokage-ame/Baccus
"""


def manifest_text(entries, engine_by_arch, xpi_size):
    lines = ["Baccus 1.0 Linux packages",
             "version: 1.0",
             "gecko: 162.0",
             "patches: Baccus patches including sm-nojit",
             "desktop-extension-xpi-bytes: %d" % xpi_size,
             "architectures: " + ", ".join(a["token"] for a in ARCHES),
             "PocketMarketOS architectures: "
             + ", ".join(a["token"] for a in POCKETMARKETOS_ARCHES),
             "phosh architectures: "
             + ", ".join(a["token"] for a in ARCHES),
             ""]
    lines.append("architecture mapping (token deb rpm arch alpine xbps):")
    for arch in ARCHES:
        lines.append("%s %s %s %s %s %s" % (
            arch["token"], arch["deb"], arch["rpm"], arch["arch"],
            arch["alpine"], arch["xbps"]))
    lines.append("")
    lines.append("engine contents by architecture:")
    for arch in ARCHES:
        engine_files = engine_by_arch.get(arch["token"], [])
        if engine_files:
            total = sum(size for _, size in engine_files)
            lines.append("%s: included, %d files, %d bytes"
                         % (arch["token"], len(engine_files), total))
        else:
            lines.append("%s: not included" % arch["token"])
    lines.append("")
    lines.append("files (name bytes sha256):")
    for name in sorted(entries):
        data = entries[name]
        lines.append("%s %d %s" % (name, len(data), sha256(data)))
    lines.append("")
    lines.append("total files: %d" % len(entries))
    return ("\n".join(lines) + "\n").encode()


def build_all(repo, engine_dirs):
    entries = {}
    engine_by_arch = {}
    tar_xz_sha = {}
    payloads = {}
    for arch in ARCHES:
        token = arch["token"]
        files, engine_files = collect_payload(repo, engine_dirs.get(token))
        payloads[token] = files
        engine_by_arch[token] = engine_files
        generic = generic_files(files)
        made = {
            "Baccus-v1.0-deb-%s.deb" % token: build_deb(files, arch),
            "Baccus-v1.0-rpm-%s.rpm" % token: build_rpm(files, arch),
            "Baccus-v1.0-arch-%s.pkg.tar.zst" % token: build_arch(files, arch),
            "Baccus-v1.0-alpine-%s.apk" % token: build_alpine(files, arch),
            "Baccus-v1.0-xbps-%s.xbps" % token: build_xbps(files, arch),
            "Baccus-v1.0-eopkg-%s.eopkg" % token: build_eopkg(files, arch),
            "Baccus-v1.0-slackware-%s.txz" % token: build_slack(files, arch),
            "Baccus-v1.0-tar-gz-%s.tar.gz" % token:
                gz(tar_bytes(generic, prefix="baccus-1.0/")),
            "Baccus-v1.0-tar-xz-%s.tar.xz" % token:
                xz(tar_bytes(generic, prefix="baccus-1.0/")),
            "Baccus-v1.0-portable-%s.zip" % token:
                zip_bytes(generic, prefix="baccus-1.0/"),
            "Baccus-v1.0-run-%s.run" % token: build_run(files, arch),
        }
        entries.update(made)
        tar_xz_sha[token] = sha256(made["Baccus-v1.0-tar-xz-%s.tar.xz" % token])
        phosh_files, _ = collect_payload(repo, engine_dirs.get(token),
                                         mobile=True)
        entries["Baccus-v1.0-phosh-deb-%s.deb" % token] = build_deb(
            phosh_files, arch, pkgname="baccus-phosh", recommends="phosh",
            provides="baccus", conflicts="baccus")
        entries["Baccus-v1.0-phosh-apk-%s.apk" % token] = build_alpine(
            phosh_files, arch, pkgname="baccus-phosh",
            deps=DEPS["phosh"], provides="baccus=1.0-r0")
        entries["Baccus-v1.0-phosh-tar-xz-%s.tar.xz" % arch["alpine"]] = \
            xz(tar_bytes(generic_files(phosh_files), prefix="baccus-1.0/"))
    entries.update(recipes(tar_xz_sha))
    for arch in POCKETMARKETOS_ARCHES:
        token = arch["token"]
        files, _ = collect_payload(
            repo, engine_dirs.get(arch["engine_token"]), mobile=True,
            pocket=True)
        generic = generic_files(files)
        entries["Baccus-v1.0-PocketMarketOS-%s.apk" % token] = \
            build_alpine(files, arch, deps=DEPS["pocketmarketos"])
        entries["Baccus-v1.0-PocketMarketOS-%s.tar.xz" % token] = \
            xz(tar_bytes(generic, prefix="baccus-1.0/"))
    entries["Baccus-v1.0-appimage-all.tar.xz"] = appdir(payloads["x86_64"])
    xpi = repo / "profile" / "extensions" / "baccus@kyrokage-ame.xpi"
    entries["README.txt"] = readme_text().encode()
    entries["MANIFEST.txt"] = manifest_text(entries, engine_by_arch,
                                            xpi.stat().st_size)
    sums = "".join("%s  %s\n" % (sha256(entries[name]), name)
                   for name in sorted(entries))
    entries["SHA256SUMS"] = sums.encode()
    return entries, engine_by_arch


def write_zip(entries, zip_path):
    zip_path.parent.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(zip_path, "w", zipfile.ZIP_DEFLATED,
                         compresslevel=6) as archive:
        for name in sorted(entries):
            info = zipfile.ZipInfo(name, (2026, 12, 15, 0, 0, 0))
            mode = 0o755 if name.endswith(".run") else 0o644
            info.external_attr = mode << 16
            info.compress_type = zipfile.ZIP_DEFLATED
            archive.writestr(info, entries[name])


def parse_rpm(data):
    assert data[:4] == bytes.fromhex("edabeedb"), "rpm lead magic"
    offset = 96
    def read_header(offset):
        assert data[offset:offset + 3] == bytes.fromhex("8eade8"), "rpm header magic"
        nindex, hsize = struct.unpack(">II", data[offset + 8:offset + 16])
        entries = []
        pos = offset + 16
        for _ in range(nindex):
            entries.append(struct.unpack(">IIII", data[pos:pos + 16]))
            pos += 16
        store = data[pos:pos + hsize]
        return entries, store, pos + hsize
    sig_entries, sig_store, offset = read_header(offset)
    offset += (8 - offset % 8) % 8
    main_entries, main_store, offset = read_header(offset)
    tags = {tag: (kind, off, count) for tag, kind, off, count in main_entries}
    def string_tag(tag):
        kind, off, count = tags[tag]
        end = main_store.index(b"\x00", off)
        return main_store[off:end].decode()
    payload = gzip.decompress(data[offset:])
    assert payload[:6] == b"070701", "rpm cpio magic"
    return {"name": string_tag(1000), "version": string_tag(1001),
            "arch": string_tag(1022), "license": string_tag(1014),
            "payload_bytes": len(payload)}


def split_gzip_streams(data):
    streams = []
    offset = 0
    while offset < len(data):
        decompressor = __import__("zlib").decompressobj(31)
        out = decompressor.decompress(data[offset:])
        consumed = len(data[offset:]) - len(decompressor.unused_data)
        streams.append((data[offset:offset + consumed], out))
        offset += consumed
    return streams


def tar_names(data):
    with tarfile.open(fileobj=io.BytesIO(data)) as tar:
        return tar.getnames()


def verify(zip_path):
    checks = []
    with zipfile.ZipFile(zip_path) as archive:
        names = archive.namelist()
        entries = {name: archive.read(name) for name in names}
    checks.append("zip entries: %d" % len(names))
    for line in entries["SHA256SUMS"].decode().splitlines():
        digest, name = line.split("  ", 1)
        assert sha256(entries[name]) == digest, "sha256 " + name
    checks.append("SHA256SUMS: all match")
    for arch in ARCHES:
        token = arch["token"]
        rpm = parse_rpm(entries["Baccus-v1.0-rpm-%s.rpm" % token])
        assert rpm["arch"] == arch["rpm"], rpm
        streams = split_gzip_streams(entries["Baccus-v1.0-alpine-%s.apk" % token])
        assert len(streams) == 2, "apk streams"
        assert ".PKGINFO" in tar_names(streams[0][1])
        assert "usr/bin/baccus" in tar_names(streams[1][1])
        arch_tar = subprocess.run(["zstd", "-q", "-d", "-c"],
                                  input=entries["Baccus-v1.0-arch-%s.pkg.tar.zst" % token],
                                  stdout=subprocess.PIPE, check=True).stdout
        assert ".PKGINFO" in tar_names(arch_tar)
        xbps_tar = subprocess.run(["zstd", "-q", "-d", "-c"],
                                  input=entries["Baccus-v1.0-xbps-%s.xbps" % token],
                                  stdout=subprocess.PIPE, check=True).stdout
        assert "./props.plist" in tar_names(xbps_tar)
        with zipfile.ZipFile(io.BytesIO(
                entries["Baccus-v1.0-eopkg-%s.eopkg" % token])) as eopkg:
            assert "metadata.xml" in eopkg.namelist()
            assert "install.tar.xz" in eopkg.namelist()
        assert "install/slack-desc" in tar_names(
            lzma.decompress(entries["Baccus-v1.0-slackware-%s.txz" % token]))
        assert "baccus-1.0/bin/baccus" in tar_names(gzip.decompress(
            entries["Baccus-v1.0-tar-gz-%s.tar.gz" % token]))
        assert "baccus-1.0/bin/baccus" in tar_names(lzma.decompress(
            entries["Baccus-v1.0-tar-xz-%s.tar.xz" % token]))
        with zipfile.ZipFile(io.BytesIO(
                entries["Baccus-v1.0-portable-%s.zip" % token])) as portable:
            assert "baccus-1.0/bin/baccus" in portable.namelist()
        run = entries["Baccus-v1.0-run-%s.run" % token]
        marker = run.index(b"__BACCUS_ARCHIVE__\n") + len(b"__BACCUS_ARCHIVE__\n")
        assert "baccus-1.0/bin/baccus" in tar_names(gzip.decompress(run[marker:]))
    for arch in POCKETMARKETOS_ARCHES:
        token = arch["token"]
        for name in ("Baccus-v1.0-PocketMarketOS-%s.apk" % token,
                     "Baccus-v1.0-phosh-apk-%s.apk" % arch["engine_token"]):
            streams = split_gzip_streams(entries[name])
            assert len(streams) == 2, name
            assert ".PKGINFO" in tar_names(streams[0][1])
            names = tar_names(streams[1][1])
            assert "usr/bin/baccus" in names
            assert "usr/bin/baccus-phosh" in names
            with tarfile.open(fileobj=io.BytesIO(streams[1][1])) as tar:
                desktop = tar.extractfile(
                    "usr/share/applications/%s.desktop" % APP_ID
                ).read().decode()
                launcher = tar.extractfile("usr/bin/baccus").read().decode()
            assert "X-Purism-FormFactor=Workstation;Mobile;" in desktop
            assert "MOZ_ENABLE_WAYLAND" in launcher
            pkginfo = tar_names(streams[0][1])
            assert pkginfo
        pocket_names = tar_names(lzma.decompress(
            entries["Baccus-v1.0-PocketMarketOS-%s.tar.xz" % token]))
        assert "baccus-1.0/bin/baccus" in pocket_names
        assert any(n.endswith("profile/extensions/baccus@kyrokage-ame.xpi")
                   for n in pocket_names), pocket_names
        assert any(n.endswith("profile/chrome/userChrome.css")
                   for n in pocket_names), pocket_names
        phosh_names = tar_names(lzma.decompress(
            entries["Baccus-v1.0-phosh-tar-xz-%s.tar.xz" % token]))
        assert "baccus-1.0/bin/baccus" in phosh_names
        assert any(n.endswith("profile/extensions/baccus@kyrokage-ame.xpi")
                   for n in phosh_names), phosh_names
        assert any(n.endswith("profile/chrome/userChrome.css")
                   for n in phosh_names), phosh_names
    assert "Baccus-v1.0-PocketMarketOS-all.APKBUILD" in entries
    assert "Baccus-v1.0-phosh-all.APKBUILD" in entries
    checks.append("PocketMarketOS apk/tar.xz and phosh apk/tar.xz: "
                  "parsed for %d "
                  "architectures" % len(POCKETMARKETOS_ARCHES))
    checks.append("rpm/apk/arch/xbps/eopkg/slackware/tar/portable/run: "
                  "headers and payloads parsed for %d architectures"
                  % len(ARCHES))
    with tempfile.TemporaryDirectory() as tmp:
        tmp_path = Path(tmp)
        deb = tmp_path / "baccus.deb"
        deb.write_bytes(entries["Baccus-v1.0-deb-x86_64.deb"])
        if shutil.which("dpkg-deb"):
            info = subprocess.run(["dpkg-deb", "--info", str(deb)],
                                  stdout=subprocess.PIPE, check=True,
                                  text=True).stdout
            assert "Package: baccus" in info
            assert "Architecture: amd64" in info
            contents = subprocess.run(["dpkg-deb", "--contents", str(deb)],
                                      stdout=subprocess.PIPE, check=True,
                                      text=True).stdout
            assert "./usr/bin/baccus" in contents
            checks.append("dpkg-deb --info/--contents: ok")
        if shutil.which("dpkg-deb"):
            phosh_deb = tmp_path / "baccus-phosh.deb"
            phosh_deb.write_bytes(entries["Baccus-v1.0-phosh-deb-x86_64.deb"])
            info = subprocess.run(["dpkg-deb", "--info", str(phosh_deb)],
                                  stdout=subprocess.PIPE, check=True,
                                  text=True).stdout
            assert "Package: baccus-phosh" in info
            contents = subprocess.run(["dpkg-deb", "--contents",
                                       str(phosh_deb)],
                                      stdout=subprocess.PIPE, check=True,
                                      text=True).stdout
            assert "./usr/bin/baccus-phosh" in contents
            checks.append("dpkg-deb phosh deb: ok")
        if shutil.which("dpkg"):
            root = tmp_path / "root"
            (root / "var/lib/dpkg").mkdir(parents=True)
            (root / "var/lib/dpkg/status").write_text("")
            proc = subprocess.run(
                ["dpkg", "--root=%s" % root, "--force-depends", "--force-script-chrootless",
                 "--install", str(deb)],
                stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
            assert proc.returncode == 0, proc.stdout
            assert (root / "usr/bin/baccus").is_file()
            checks.append("dpkg --root install x86_64 deb: ok")
        tar_path = tmp_path / "baccus.tar.xz"
        tar_path.write_bytes(entries["Baccus-v1.0-tar-xz-x86_64.tar.xz"])
        with tarfile.open(tar_path) as tar:
            tar.extractall(tmp_path, filter="data")
        launcher = tmp_path / "baccus-1.0/bin/baccus"
        version = subprocess.run([str(launcher), "--baccus-version"],
                                 stdout=subprocess.PIPE, text=True)
        assert version.stdout.strip() == "Baccus 1.0", version.stdout
        status = subprocess.run([str(launcher), "--baccus-engine-status"],
                                stdout=subprocess.PIPE, text=True)
        checks.append("launcher --baccus-version: Baccus 1.0")
        checks.append("launcher --baccus-engine-status: %s (exit %d)"
                      % (status.stdout.strip(), status.returncode))
        run_path = tmp_path / "baccus.run"
        run_path.write_bytes(entries["Baccus-v1.0-run-x86_64.run"])
        run_path.chmod(0o755)
        run_dir = tmp_path / "run-out"
        env = dict(os.environ, BACCUS_RUN_DIR=str(run_dir))
        proc = subprocess.run([str(run_path), "--baccus-version"],
                              stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                              text=True, env=env, cwd=tmp)
        assert "Baccus 1.0" in proc.stdout, proc.stdout
        assert (run_dir / "bin/baccus").is_file()
        checks.append("run package extract and --baccus-version: ok")
    return checks


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--repo", default=str(Path(__file__).resolve().parent.parent))
    parser.add_argument("--out", default=None)
    parser.add_argument("--zip", default=None)
    parser.add_argument("--engine-dir", action="append", default=[],
                        metavar="TOKEN=PATH")
    parser.add_argument("--verify", default=None, metavar="ZIP")
    args = parser.parse_args()
    if args.verify:
        for line in verify(Path(args.verify)):
            print(line)
        return 0
    repo = Path(args.repo)
    engine_dirs = {}
    for item in args.engine_dir:
        token, _, path = item.partition("=")
        engine_dirs[token] = path
    for arch in ARCHES:
        env_value = os.environ.get("BACCUS_ENGINE_DIR_" + arch["token"].upper())
        if env_value and arch["token"] not in engine_dirs:
            engine_dirs[arch["token"]] = env_value
    entries, engine_by_arch = build_all(repo, engine_dirs)
    if args.out:
        out_dir = Path(args.out)
        out_dir.mkdir(parents=True, exist_ok=True)
        for name, data in entries.items():
            target = out_dir / name
            target.write_bytes(data)
            if name.endswith(".run"):
                target.chmod(0o755)
        print("out: %s (%d files)" % (out_dir, len(entries)))
    zip_path = Path(args.zip) if args.zip else (
        repo.parent / "release" / "Baccus-v1.0-linux-packages.zip")
    write_zip(entries, zip_path)
    data = zip_path.read_bytes()
    print("zip: %s" % zip_path)
    print("zip-bytes: %d" % len(data))
    print("zip-sha256: %s" % sha256(data))
    print("files: %d" % len(entries))
    for arch in ARCHES:
        engine_files = engine_by_arch[arch["token"]]
        print("engine %s: %d files" % (arch["token"], len(engine_files)))
    for line in verify(zip_path):
        print("verify: " + line)
    return 0


if __name__ == "__main__":
    sys.exit(main())
