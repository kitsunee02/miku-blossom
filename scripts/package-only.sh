#!/usr/bin/env bash
# The ROM is already compiled (target_files is complete in the restored out/) and only zipping the OTA package
# failed for lack of disk space. Run that one step directly.
# Used when patches/<version>/package-only exists. Run from anywhere; status is written by build-stage.sh.
set -euo pipefail
source "$(dirname "$0")/env.sh"
cd "$SRC"

OUT="out/target/product/$DEVICE"
TF="$OUT/obj/PACKAGING/target_files_intermediates/${ROM_PRODUCT:-lineage_blossom}-target_files"
[[ -f "$TF/META/misc_info.txt" ]] || { echo "[package] no complete target_files at $TF" >&2; exit 1; }
[[ -f vendor/lineage-priv/keys/releasekey.pk8 ]] || { echo "[package] signing key is missing" >&2; exit 1; }

# (scripts/prune.sh already removed the unneeded source, before out/ was restored.)
rm -rf out/soong/.temp
mkdir -p out/soong/.temp
df -h "$ROM_ROOT"

JDK="$(ls -d "$SRC"/prebuilts/jdk/jdk*/linux-x86/bin | sort -V | tail -1)"
export PATH="$SRC/out/host/linux-x86/bin:$SRC/system/extras/ext4_utils:$JDK:$PATH"
export TMPDIR="$SRC/out/soong/.temp"

# Same name Avium's bacon rule uses: <display version>-Unofficial-Vanilla.zip
VERSION="$(grep -h '^ro.avium.display.version=' "$OUT"/product/etc/build.prop | head -1 | cut -d= -f2)"
[[ -n "$VERSION" ]] || { echo "[package] ro.avium.display.version not found" >&2; exit 1; }
FLAVOR=Vanilla
[[ "${WITH_GMS:-}" == true ]] && FLAVOR=GMS
NAME="$VERSION-Unofficial-$FLAVOR.zip"

out/host/linux-x86/bin/ota_from_target_files --verbose --path out/host/linux-x86 \
  -k vendor/lineage-priv/keys/releasekey --output_metadata_path "$OUT/ota_metadata" "$TF" "$OUT/$NAME"
(cd "$OUT" && sha256sum "$NAME" > "$NAME.sha256sum")
df -h "$ROM_ROOT"
ls -lh "$OUT/$NAME"
