#!/usr/bin/env bash
# scope: all
# Android 16 changed android::base::Basename() (and Dirname/WriteStringToFd) to take std::string_view.
# The stock MediaTek blobs (libnvram.so, libsysenv.so) still import the old const std::string&
# symbol, so nvram HAL, mnld, ccci_fsd, ccci_mdinit and fuelgauged_nvram die with
#   CANNOT LINK EXECUTABLE ... cannot locate symbol "_ZN7android4base8BasenameERKNSt3__1..."
# and the audio HAL then crashes in a loop (boot animation forever).
# The device tree already ships libshim_base (old-signature wrappers) and its extract-files.sh adds it
# as NEEDED, but the blob repo is not extracted that way and the module is not installed.
# This script: (1) installs libshim_base, (2) adds it as NEEDED to the blobs that import the symbol.
set -euo pipefail
SRC="${SRC:-$PWD}"
cd "$SRC"
LIST="${TOUCH_LIST:-${ROM_ROOT:-$SRC/..}/touch-after-normalize.txt}"
DT=device/xiaomi/blossom
VB=vendor/xiaomi/blossom

if [[ ! -f "$DT/libshims/Android.bp" ]] || ! grep -q 'name: "libshim_base"' "$DT/libshims/Android.bp"; then
  echo "[libshim_base] the device tree has no libshim_base module, skipping"; exit 0
fi

# 1. install the shim
if ! grep -Eq '(^|[[:space:]])libshim_base([[:space:]\\]|$)' "$DT/device.mk"; then
  printf '\n# libbase compatibility for the stock MediaTek blobs (Basename/Dirname with const std::string&)\nPRODUCT_PACKAGES += libshim_base\n' >> "$DT/device.mk"
  echo "$DT/device.mk" >> "$LIST" 2>/dev/null || true
  echo "[libshim_base] added to PRODUCT_PACKAGES"
else
  echo "[libshim_base] already in PRODUCT_PACKAGES"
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
