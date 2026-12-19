#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
CC="${CC:-clang}"
OUT="${TMPDIR:-/tmp}/baccus-drm-test"
mkdir -p "$OUT"
"$CC" -std=c99 -Wall -Wextra -Werror -O2 -o "$OUT/drm_test" \
    scripts/drm_test.c core/drm/baccus_drm.c core/drm/baccus_aes128.c core/drm/baccus_sha256.c core/drm/baccus_gmp_cdm.c
"$OUT/drm_test"
for target in \
    aarch64-linux-gnu x86_64-linux-gnu armv7-linux-gnueabihf i686-linux-gnu \
    riscv64-linux-gnu loongarch64-linux-gnu \
    aarch64-apple-ios armv7-apple-ios arm64-apple-darwin x86_64-apple-darwin \
    x86_64-pc-windows-msvc aarch64-pc-windows-msvc i686-pc-windows-msvc
do
    total=0
    for src in core/drm/baccus_drm.c core/drm/baccus_aes128.c core/drm/baccus_sha256.c core/drm/baccus_gmp_cdm.c; do
        obj="$OUT/$(basename "$src" .c)-$target.o"
        "$CC" -std=c99 -Wall -Wextra -Werror -O2 -ffreestanding -target "$target" -c "$src" -o "$obj"
        size=$(wc -c < "$obj")
        total=$((total + size))
    done
    echo "cross $target ok objects_total=$total"
done
