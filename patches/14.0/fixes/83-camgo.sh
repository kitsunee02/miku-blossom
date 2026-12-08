#!/usr/bin/env bash
# scope: all
# Camera Go (com.google.android.apps.cameralite, prebuilt from packages/apps/CamGo, synced by
# manifests/14.0/device.xml) as the camera. 32-bit only (armeabi-v7a), runs through the device's
# second ABI. Its Android.bp overrides Camera2, Aperture, GoogleCamera, GoogleCameraGo and MiuiCamera.
# Installed from the device tree makefile, only when the project is present. Idempotent.
set -euo pipefail
cd "${SRC:?SRC must be set to the source tree}"
DT="${DT:-device/xiaomi/blossom}"
MK="$DT/device.mk"
[[ -f packages/apps/CamGo/Android.bp ]] || { echo "[fix83] packages/apps/CamGo missing, skipping"; exit 0; }
[[ -f "$MK" ]] || { echo "::error::[fix83] $MK missing"; exit 1; }
if ! grep -q "packages/apps/CamGo" "$MK"; then
  printf '\n# Camera Go (fix 83)\nifneq ($(wildcard packages/apps/CamGo/Android.bp),)\nPRODUCT_PACKAGES += CamGo\nendif\n' >> "$MK"
  echo "[fix83] added CamGo to $MK"
else
  echo "[fix83] already applied"
fi
