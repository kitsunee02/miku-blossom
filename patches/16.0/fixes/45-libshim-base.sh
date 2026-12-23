#!/usr/bin/env bash
# scope: all
# Android 16 changed android::base::Basename() (and Dirname/WriteStringToFd) to take std::string_view.
# The stock MediaTek blobs (libnvram.so, libsysenv.so) still import the old const std::string&
# symbol, so nvram HAL, mnld, ccci_fsd, ccci_mdinit and fuelgauged_nvram die with
#   CANNOT LINK EXECUTABLE ... cannot locate symbol "_ZN7android4base8BasenameERKNSt3__1..."
# and the audio HAL then crashes in a loop (boot animation forever).
# The device tree already ships libshim_base (old-signature wrappers) and its extract-files.sh adds it
# as NEEDED, but the blob repo is not extracted that way and the module is not installed.
# This script: (1) copies a prebuilt libshim_base, (2) adds it as NEEDED to the blobs that import the symbol.
set -euo pipefail
SRC="${SRC:-$PWD}"
cd "$SRC"
LIST="${TOUCH_LIST:-${ROM_ROOT:-$SRC/..}/touch-after-normalize.txt}"
DT=device/xiaomi/blossom
VB=vendor/xiaomi/blossom
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="${REPO_DIR:-$(cd "$HERE/../../.." && pwd)}"

# 1. install the shim. NOT through PRODUCT_PACKAGES: with the Soong module in the product the
#    Soong analysis never finished (4.6 h per stage, soong_build at the memory cap). The shim is
#    shipped as two small prebuilt .so files (built from the device tree libshims/libbase) and
#    copied with PRODUCT_COPY_FILES instead.
PB="$REPO_DIR/patches/16.0/prebuilt/libshim_base"
[[ -f "$PB/lib/libshim_base.so" && -f "$PB/lib64/libshim_base.so" ]] || { echo "[libshim_base] prebuilt libs missing in $PB" >&2; exit 1; }
for d in lib lib64; do
  mkdir -p "$VB/proprietary/vendor/$d"
  install -m 0644 "$PB/$d/libshim_base.so" "$VB/proprietary/vendor/$d/libshim_base.so"
done
if ! grep -q 'ci: libshim_base' "$DT/device.mk"; then
  {
    printf '\n# ci: libshim_base (libbase compatibility for the stock MediaTek blobs, Basename/Dirname with const std::string&)\n'
    printf 'PRODUCT_COPY_FILES += \\\n'
    printf '    vendor/xiaomi/blossom/proprietary/vendor/lib/libshim_base.so:$(TARGET_COPY_OUT_VENDOR)/lib/libshim_base.so \\\n'
    printf '    vendor/xiaomi/blossom/proprietary/vendor/lib64/libshim_base.so:$(TARGET_COPY_OUT_VENDOR)/lib64/libshim_base.so\n'
  } >> "$DT/device.mk"
  echo "$DT/device.mk" >> "$LIST" 2>/dev/null || true
  echo "[libshim_base] copy rules added to device.mk"
else
  echo "[libshim_base] copy rules already in device.mk"
fi

# 2. link the blobs to it
if ! command -v patchelf >/dev/null 2>&1; then
  echo "[libshim_base] patchelf not found; blobs NOT patched" >&2; exit 1
fi
n=0
while IFS= read -r f; do
  if patchelf --print-needed "$f" | grep -qx 'libshim_base.so'; then
    echo "[libshim_base] already linked: $f"; continue
  fi
  if ! strings -a "$f" | grep -q '_ZN7android4base8BasenameERKNSt3__112basic_stringI'; then
    echo "[libshim_base] $f does not import the old Basename, leaving it"; continue
  fi
  patchelf --add-needed libshim_base.so "$f"
  echo "$f" >> "$LIST" 2>/dev/null || true
  echo "[libshim_base] patched: $f"; n=$((n + 1))
done < <(find "$VB" -type f \( -name 'libnvram.so' -o -name 'libsysenv.so' \) 2>/dev/null | sort)
echo "[libshim_base] patched $n blob(s)"
