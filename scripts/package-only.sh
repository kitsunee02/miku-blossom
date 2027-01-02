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

# OrangeFox rejects three newer updater-script commands and aborts the install; drop those lines, then
# sign the zip again (editing it breaks the whole-file signature).
W="$(mktemp -d)"
S=META-INF/com/google/android/updater-script
unzip -q "$OUT/$NAME" "$S" -d "$W"
sed -i -E '/^(package_extract_dir|set_metadata_recursive|delete_recursive)\(.*;[[:space:]]*$/d' "$W/$S"
(cd "$W" && zip -q "$SRC/$OUT/$NAME" "$S")
if java -Xmx4096m -Djava.library.path=out/host/linux-x86/lib64 -jar out/host/linux-x86/framework/signapk.jar \
     -w vendor/lineage-priv/keys/releasekey.x509.pem vendor/lineage-priv/keys/releasekey.pk8 \
     "$OUT/$NAME" "$W/signed.zip"; then
  mv "$W/signed.zip" "$OUT/$NAME"
else
  echo "::warning::re-signing failed; the zip installs in OrangeFox but its signature does not verify"
fi
rm -rf "$W"
echo "[package] updater-script lines left: $(unzip -p "$OUT/$NAME" "$S" | wc -l)"

# Report whether the device fixes are really in what was packaged.
grep -a -q '_ZN11unwindstack3Elf8GetRelPcEyPNS_7MapInfoE' "$OUT/vendor/lib/libunwindstack.so" \
  || echo "::warning::vendor libunwindstack.so lacks the camera symbol"
BT="$(openssl x509 -in vendor/lineage-priv/keys/blossom-bluetooth.x509.pem -outform der | od -An -v -tx1 | tr -d ' \n')"
grep -q "$BT" "$OUT/system/etc/selinux/plat_mac_permissions.xml" \
  || echo "::warning::plat_mac_permissions.xml lacks the Bluetooth certificate"
(cd "$OUT" && sha256sum "$NAME" > "$NAME.sha256sum")
df -h "$ROM_ROOT"
ls -lh "$OUT/$NAME"
