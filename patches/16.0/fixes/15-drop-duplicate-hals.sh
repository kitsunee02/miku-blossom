#!/usr/bin/env bash
# scope: all
# Duplicate HAL modules: hardware/clover/interfaces/sensors defines
# android.hardware.sensors@2.0-subhal-impl-1.0 which hardware/mediatek/sensors also defines
# (base_rules.mk:319 "already defined"). Drop the Clover/AOSP copies the MediaTek HALs replace.
set -euo pipefail
for d in \
  hardware/clover/interfaces/sensors \
  hardware/clover/interfaces/biometrics/fingerprint \
  hardware/interfaces/biometrics/fingerprint/2.1/default; do
  if [[ -e "$d" ]]; then rm -rf "$d"; echo "[fixups] removed $d"; else echo "[fixups] $d not present"; fi
done
