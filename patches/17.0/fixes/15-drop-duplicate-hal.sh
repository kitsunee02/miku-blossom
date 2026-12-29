#!/usr/bin/env bash
# scope: all
# Duplicate HAL modules: AOSP hardware/interfaces/biometrics/fingerprint/2.1/default defines the fingerprint@2.1 service that
# hardware/mediatek (the device's HALs) also defines ("already defined"). Drop the AOSP copy the MediaTek HAL replaces.
# Same fix as bliss-17 (without the hardware/bliss paths, which Avium does not have).
set -euo pipefail
for d in hardware/interfaces/biometrics/fingerprint/2.1/default; do
  if [[ -e "$d" ]]; then rm -rf "$d"; echo "[fixups] removed $d"; else echo "[fixups] $d not present"; fi
done
