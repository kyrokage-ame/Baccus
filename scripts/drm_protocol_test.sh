#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
CC="${CC:-clang}"
OUT="${TMPDIR:-/tmp}/baccus-drm-protocol-test"
mkdir -p "$OUT"
"$CC" -std=c99 -Wall -Wextra -Werror -O2 -o "$OUT/drm_protocol_test" \
    scripts/drm_protocol_test.c core/drm/baccus_protocol.c core/drm/baccus_drm.c \
    core/drm/baccus_aes128.c core/drm/baccus_sha256.c
"$OUT/drm_protocol_test"
for target in \
    aarch64-linux-gnu x86_64-linux-gnu armv7-linux-gnueabihf i686-linux-gnu \
    riscv64-linux-gnu loongarch64-linux-gnu \
    aarch64-apple-ios armv7-apple-ios arm64-apple-darwin x86_64-apple-darwin \
    x86_64-pc-windows-msvc aarch64-pc-windows-msvc i686-pc-windows-msvc
do
    obj="$OUT/baccus_protocol-$target.o"
    "$CC" -std=c99 -Wall -Wextra -Werror -O2 -ffreestanding -target "$target" \
        -c core/drm/baccus_protocol.c -o "$obj"
    size=$(wc -c < "$obj")
    echo "cross $target ok object=$size"
done
