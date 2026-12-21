#!/usr/bin/env bash
# scope: all
# AOSP android-16.0.0_r3 hardware/interfaces/audio/common/all-versions/default/Android.bp selects on
# soong_config_variable("android_hardware_audio", "skip_speaker_layout_channel_mask_field") with string branches,
# but the device tree declares it with soong_config_set_bool -> Soong analysis fails ("branches ... bool, found string").
# Declare it as a plain string variable instead.
set -euo pipefail
f=device/xiaomi/blossom/device.mk
[[ -f "$f" ]] || { echo "::error::$f missing"; exit 1; }
sed -i 's#soong_config_set_bool,android_hardware_audio,skip_speaker_layout_channel_mask_field#soong_config_set,android_hardware_audio,skip_speaker_layout_channel_mask_field#' "$f"
grep -q "soong_config_set,android_hardware_audio,skip_speaker_layout_channel_mask_field" "$f" \
  || echo "[fixups] skip_speaker_layout_channel_mask_field not set in $f (nothing to change)"
