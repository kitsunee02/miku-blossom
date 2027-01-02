#!/usr/bin/env bash
# scope: all
# A resumed build restores out/ with the old prebuilt kernel in it. Touch the synced one (Nadeko with PSI,
# which lmkd needs) so the boot image is rebuilt from it.
set -euo pipefail
k=device/xiaomi/blossom-kernel/kernel
n=$(gzip -dc < "$k" | grep -a -c 'pressure/memory') || { echo "::error::$k has no PSI support"; exit 1; }
echo "[fixups] prebuilt kernel has PSI"
printf '%s\n' "$k" >> "${ROM_ROOT:?}/touch-after-normalize.txt"
