#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
CC="${CC:-clang}"
if [ -n "${CXX:-}" ]; then
    :
elif command -v clang++ >/dev/null 2>&1; then
    CXX=clang++
else
    CXX=g++
fi
OUT="${TMPDIR:-/tmp}/baccus-drm-shim-test"
mkdir -p "$OUT"
DRM_SOURCES="core/drm/baccus_drm.c core/drm/baccus_aes128.c core/drm/baccus_sha256.c core/drm/baccus_gmp_cdm.c"
for src in $DRM_SOURCES; do
    obj="$OUT/$(basename "$src" .c).o"
    "$CC" -std=c99 -Wall -Wextra -Werror -O2 -fPIC -fvisibility=hidden -c "$src" -o "$obj"
done
"$CXX" -std=c++17 -Wall -Wextra -Werror -O2 -fPIC -fvisibility=hidden \
    -fno-exceptions -fno-rtti -shared \
    core/drm/gmp_shim/baccus_cdm_shim.cpp \
    "$OUT/baccus_drm.o" "$OUT/baccus_aes128.o" "$OUT/baccus_sha256.o" \
    "$OUT/baccus_gmp_cdm.o" \
    -o "$OUT/libbaccus-drm.so"
echo "shim exports:"
nm -D --defined-only "$OUT/libbaccus-drm.so" | grep -E 'InitializeCdmModule_4|CreateCdmInstance|DeinitializeCdmModule|GetCdmVersion'
export_count=$(nm -D --defined-only "$OUT/libbaccus-drm.so" | wc -l)
echo "shim dynamic defined symbols: $export_count"
"$CXX" -std=c++17 -Wall -Wextra -Werror -O2 \
    scripts/drm_shim_test.cpp \
    "$OUT/baccus_drm.o" "$OUT/baccus_aes128.o" "$OUT/baccus_sha256.o" \
    "$OUT/baccus_gmp_cdm.o" \
    -ldl -o "$OUT/drm_shim_test"
"$OUT/drm_shim_test" "$OUT/libbaccus-drm.so"
ls -l "$OUT/libbaccus-drm.so"
