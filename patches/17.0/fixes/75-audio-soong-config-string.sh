#!/usr/bin/env bash
# scope: all
# On Android 16 QPR1 hardware/interfaces/audio/common/all-versions/default/Android.bp selects on
# soong_config_variable("android_hardware_audio", "skip_speaker_layout_channel_mask_field") with string
# branches ("true": ...), and the device tree's soong_config_set_bool then fails Soong analysis
# ("Expected all branches of a select ... to have type bool, found string").
# Only switch the device tree to a string variable when the tree's Android.bp uses it that way.
set -euo pipefail
bp=hardware/interfaces/audio/common/all-versions/default/Android.bp
f=device/xiaomi/blossom/device.mk
[[ -f "$f" ]] || { echo "::error::$f missing"; exit 1; }
if [[ -f "$bp" ]] && grep -A6 'skip_speaker_layout_channel_mask_field' "$bp" | grep -q '"true"[[:space:]]*:'; then
  sed -i 's#soong_config_set_bool,android_hardware_audio,skip_speaker_layout_channel_mask_field#soong_config_set,android_hardware_audio,skip_speaker_layout_channel_mask_field#' "$f"
  echo "[fixups] android_hardware_audio skip_speaker_layout_channel_mask_field declared as string"
else
  echo "[fixups] audio Android.bp does not select on string \"true\"; leaving soong_config_set_bool"
fi
