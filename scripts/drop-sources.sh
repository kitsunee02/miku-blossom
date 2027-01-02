#!/usr/bin/env bash
# Delete the source trees that making the OTA zip never reads, to free workspace disk.
# Only for use after target_files is complete. Kept: build, system, device, vendor, bootable,
# external/avb (AVB test keys), prebuilts/jdk and prebuilts/build-tools.
set -euo pipefail
source "$(dirname "$0")/env.sh"
cd "$SRC"
echo "[drop-sources] removing source that packaging does not read"
rm -rf frameworks packages cts test toolchain developers development kernel \
  prebuilts/{clang,rust,sdk,module_sdk,go,gcc,android-emulator}
if [[ -d external ]]; then
  find external -mindepth 1 -maxdepth 1 ! -name avb -exec rm -rf {} +
fi
sync
sudo fstrim "$ROM_ROOT" 2>/dev/null || true
df -h "$ROM_ROOT"
