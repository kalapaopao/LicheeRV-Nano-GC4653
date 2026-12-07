#!/usr/bin/env bash
# GC4653 720p capture with 360p hardware-scaled web preview.
# Build outputs remain under this module.
# Requires Sipeed SDK/toolchain in speed-fry/workspace (not shipped to GitHub).
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SPEED="${SPEEDFRY_ROOT:-$HERE/../../speed-fry}"

CAMERA="$SPEED/workspace/camera"
SDK="$SPEED/workspace/LicheeRV-Nano-Build"
TC="$SDK/host-tools/gcc/riscv64-linux-musl-x86_64/bin/riscv64-unknown-linux-musl"
OBJ="$HERE/build/obj"
OUTPUT="$HERE/build/camera-preview80"

die(){ printf 'BUILD_ERROR: %s\n' "$*" >&2; exit 1; }
[[ -x "$TC-gcc" && -x "$TC-g++" ]] || die "RISC-V musl compiler not installed: $TC-{gcc,g++}"
[[ -d "$CAMERA/src/common" && -d "$CAMERA/src/sensor" ]] || die "camera sources are missing: $CAMERA"
[[ -d "$CAMERA/sdk/board-libs" ]] || die "board linkage libraries missing: $CAMERA/sdk/board-libs"
[[ -f "$CAMERA/src/exports.list" ]] || die "exports list missing"
[[ -f "$SDK/middleware/v2/3rdparty/inih/ini.c" ]] || die "inih sources missing from SDK"
[[ "$OUTPUT" = "$OBJ/../camera-preview80" || "$OUTPUT" = "${OBJ%/*}/camera-preview80" ]] || die "Output must be inside the module build directory"
mkdir -p "$OBJ"

INC=(
 -I"$SDK/middleware/v2/include"
 -I"$SDK/middleware/v2/include/isp/sg200x"
 -I"$SDK/osdrv/interdrv/v2/include/common/uapi"
 -I"$SDK/osdrv/interdrv/v2/include/chip/mars/uapi"
 -I"$CAMERA/src/common"
 -I"$CAMERA/src/sensor"
)
FLAGS=(
 -O2 -fPIC -ffunction-sections -fdata-sections
 -DARCH_CV181X -DARCH_SG200X -DUSE_USER_SEN_DRIVER=1
 -DSENSOR_GCORE_GC4653
 -DSENSOR0_TYPE=GCORE_GC4653_MIPI_4M_30FPS_10BIT
 -DSENSOR1_TYPE=GCORE_GC4653_MIPI_4M_30FPS_10BIT
)

echo "BUILD_TARGET=GC4653 720p capture to 360p VPSS preview"
echo "BUILD_ROOT=$HERE"
echo "BUILD_OUTPUT=$OUTPUT"
echo "BUILD_TOOLCHAIN=$TC"

# Build the common CVITEK and sensor objects from the SDK/reference source,
# rather than relying on stale speed-fry/build-preview-hd/*.o.
objects=()
for n in sys vi isp sensor bin platform vpss; do
  src="$CAMERA/src/common/sample_common_$n.c"
  [[ -f "$src" ]] || die "Missing common source: $src"
  dest="$OBJ/common_$n.o"
  [[ -s "$dest" && "$dest" -nt "$src" ]] || "$TC-gcc" "${FLAGS[@]}" "${INC[@]}" -c "$src" -o "$dest"
  objects+=("$dest")
done
"$TC-gcc" "${FLAGS[@]}" "${INC[@]}" -c "$SDK/middleware/v2/3rdparty/inih/ini.c" -o "$OBJ/ini.o"
objects+=("$OBJ/ini.o")
"$TC-gcc" "${FLAGS[@]}" -c "$CAMERA/src/atomic_compat.c" -o "$OBJ/atomic.o"
objects+=("$OBJ/atomic.o")
for src in "$CAMERA"/src/sensor/*.c; do
  [[ -f "$src" ]] || die "No GC4653 sensor sources in $CAMERA/src/sensor"
  dest="$OBJ/$(basename "$src" .c).o"
  [[ -s "$dest" && "$dest" -nt "$src" ]] || "$TC-gcc" "${FLAGS[@]}" "${INC[@]}" -c "$src" -o "$dest"
  objects+=("$dest")
done
"$TC-g++" -std=c++11 "${FLAGS[@]}" "${INC[@]}" \
  -c "$HERE/camera_36long.cpp" -o "$OBJ/main.o"
objects=("$OBJ/main.o" "${objects[@]}")

cd "$CAMERA"
"$TC-g++" \
 -Wl,--dynamic-list=src/exports.list -Wl,--gc-sections \
 -Wl,-rpath,'$ORIGIN/../lib:/code/camera/lib:/mnt/system/usr/lib:/mnt/system/usr/lib/3rd' \
 -Wl,-rpath-link,sdk/board-libs -Lsdk/board-libs \
 -o "$OUTPUT" "${objects[@]}" \
 -Wl,--no-as-needed -lsys -lvpu -lvenc -lcvi_bin -lcvi_bin_isp \
 -lisp -lisp_algo -lae -lawb -laf -lm -lpthread -ldl -latomic \
 -static-libstdc++ -static-libgcc
file "$OUTPUT"
sha256sum "$OUTPUT"
echo "BUILD_RESULT=SUCCESS"
