#!/usr/bin/env bash
# scope: baked
# STORAGE: super group is capped at BOARD_MAIN_SIZE (~4.5 GiB, ext4 only on the stock kernel).
# Merge identical blocks in the ext4 images when apps are baked in (microg / gms). Not for vanilla:
# shared blocks make the images awkward to modify or sideload over.
set -euo pipefail
bc=device/xiaomi/blossom/BoardConfig.mk
[[ -f "$bc" ]] || { echo "[fixups] $bc not found, skipping"; exit 0; }
if grep -q "BOARD_EXT4_SHARE_DUP_BLOCKS" "$bc"; then echo "[fixups] SHARE_DUP_BLOCKS already set"; exit 0; fi
printf '\n# ci: ext4 dedup for baked-in apps\nBOARD_EXT4_SHARE_DUP_BLOCKS := true\n' >> "$bc"
echo "[fixups] BoardConfig.mk: BOARD_EXT4_SHARE_DUP_BLOCKS := true"
