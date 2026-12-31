#!/usr/bin/env bash
# scope: all
# blossom ships legacy HIDL PowerVR gralloc; let libui fall back to mapper 2/3 on API 36+.
set -euo pipefail
f=device/xiaomi/blossom/device.mk
[[ -f "$f" ]] || { echo "::error::$f missing"; exit 1; }
if ! grep -q 'libui,legacy_gralloc' "$f"; then
  printf '\n$(call soong_config_set_bool,libui,legacy_gralloc,true)\n' >> "$f"
  echo "[fixups] libui: legacy_gralloc enabled"
fi
