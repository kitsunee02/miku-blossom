#!/usr/bin/env bash
# scope: all
# The vendor blob vendor.mediatek.hardware.mtkpower@1.0-service is a 32-bit ELF that needs
# android.hardware.power-service-mediatek.so ("library not found: needed by main executable").
# hardware/mediatek builds that module for 64-bit only (LOCAL_MULTILIB := 64), so make it build
# 32 + 64 bit and drop its VINTF fragment: the device already declares IPower/default through the
# libperfmgr power HAL, a second declaration would conflict in check_vintf.
# device.mk installs the 32-bit variant (android.hardware.power-service-mediatek:32). Idempotent.
set -euo pipefail
MK="hardware/mediatek/aidl/power-mediatek/Android.mk"
if [[ ! -f "$MK" ]]; then
  echo "[fixups] mtk-power: $MK not found, skipping"
  exit 0
fi
sed -i 's/^LOCAL_MULTILIB := 64$/LOCAL_MULTILIB := both/' "$MK"
sed -i '/^LOCAL_VINTF_FRAGMENTS := power-mtk.xml$/d' "$MK"
grep -n 'MULTILIB\|VINTF' "$MK" || true
echo "[fixups] mtk-power: power-service-mediatek set to multilib both, no vintf fragment"
