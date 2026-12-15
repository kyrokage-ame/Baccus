#!/bin/sh
set -eu
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
ENGINE_SRC="${BACCUS_ENGINE_SRC:-$HOME/workspace/iphone7-browser/engine-src}"
SRC="${BACCUS_GECKO_SRC:-$ENGINE_SRC/firefox-162.0}"
TOOLS="${BACCUS_TOOLS:-$HOME/workspace/tools}"
SDK="${IPHONEOS_SDK_DIR:-$TOOLS/theos/sdks/iPhoneOS15.6.sdk}"
LLVM_BIN="${LLVM_BIN:-/usr/lib/llvm-23/bin}"
export RUSTUP_HOME="${RUSTUP_HOME:-$ENGINE_SRC/rustup}"
export CARGO_HOME="${CARGO_HOME:-$ENGINE_SRC/cargo}"
export IPHONEOS_SDK_DIR="$SDK"
export SDKROOT="$SDK"
export LIBCLANG_PATH="${LIBCLANG_PATH:-$ENGINE_SRC/host-tools/libclang}"
mkdir -p "$LIBCLANG_PATH"
ln -sf /usr/lib/x86_64-linux-gnu/libclang-23.so.23 "$LIBCLANG_PATH/libclang.so"
export WASI_SYSROOT="${WASI_SYSROOT:-$TOOLS/wasi/wasi-sdk-25.0-x86_64-linux/share/wasi-sysroot}"
export WASM_CC="${WASM_CC:-$TOOLS/wasi/wasi-sdk-25.0-x86_64-linux/bin/clang}"
export WASM_CXX="${WASM_CXX:-$TOOLS/wasi/wasi-sdk-25.0-x86_64-linux/bin/clang++}"
export IPHONEOS_DEPLOYMENT_TARGET=15.0
export CC="$LLVM_BIN/clang"
export CXX="$LLVM_BIN/clang++"
export HOST_CC="$LLVM_BIN/clang"
export HOST_CXX="$LLVM_BIN/clang++"
export AR="$LLVM_BIN/llvm-ar"
export RANLIB="$LLVM_BIN/llvm-ranlib"
export STRIP="$LLVM_BIN/llvm-strip"
export NM="$LLVM_BIN/llvm-nm"
export OBJDUMP="$LLVM_BIN/llvm-objdump"
export CARGO_BUILD_JOBS="${CARGO_BUILD_JOBS:-2}"
export RUSTFLAGS="${RUSTFLAGS:--C debuginfo=0}"
export PATH="$ENGINE_SRC/host-tools/bin:$CARGO_HOME/bin:$LLVM_BIN:$TOOLS/theos/toolchain/linux/iphone/bin:$PATH"
export MOZCONFIG="$ROOT/build/mozconfig.baccus-ios"
export MOZ_BUILD_DATE="${MOZ_BUILD_DATE:-20261215000000}"
export MOZBUILD_STATE_PATH="${MOZBUILD_STATE_PATH:-$ENGINE_SRC/mozbuild-ios}"
SEEN_APPLIED=0
for patch in "$ROOT"/patches/gecko/*.patch; do
    if git -C "$SRC" apply --reverse --check "$patch" 2>/dev/null; then
        echo "already-applied $(basename "$patch")"
        SEEN_APPLIED=1
    elif git -C "$SRC" apply --check "$patch" 2>/dev/null; then
        git -C "$SRC" apply "$patch"
        echo "applied $(basename "$patch")"
    elif [ "$SEEN_APPLIED" = "1" ]; then
        echo "superseded-by-later-patch $(basename "$patch")"
    else
        echo "patch conflict on unpatched tree: $patch" >&2
        exit 1
    fi
done
mkdir -p "$SDK/usr/include/xpc"
cp "$ROOT/build/ios-sdk-overlay/usr/include/xpc/xpc.h" "$SDK/usr/include/xpc/xpc.h"
cp "$ROOT/build/ios-sdk-overlay/usr/include/c++/v1/source_location" "$SDK/usr/include/c++/v1/source_location"
python3 - "$SRC/Cargo.toml" <<'PY'
import pathlib
import re
import sys

path = pathlib.Path(sys.argv[1])
text = path.read_text()
text = re.sub(
    r"(\[profile\.release\]\nopt-level = )2\n",
    r"\g<1>1\n",
    text,
    count=1,
)
for package in ("firefox-on-glean", "style"):
    header = f"[profile.release.package.{package}]"
    if header not in text:
        text = text.replace(
            "\n# Megazord profiles:",
            f"\n{header}\nopt-level = 0\ncodegen-units = 16\n\n# Megazord profiles:",
            1,
        )
path.write_text(text)
PY
rustup target add aarch64-apple-ios
cd "$SRC"
./mach configure
attempt=1
while :; do
    if ./mach build -j2; then
        break
    fi
    if [ "$attempt" -ge 12 ]; then
        exit 1
    fi
    attempt=$((attempt + 1))
    sleep 20
done
ls -la "$ENGINE_SRC/obj-baccus-ios/dist/bin"
