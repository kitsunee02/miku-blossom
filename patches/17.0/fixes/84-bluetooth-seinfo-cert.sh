#!/usr/bin/env bash
# scope: all
# The Bluetooth APK inside the com.android.bt module ships signed with the module's own certificate
# (CN=com.android.bluetooth.services), but SELinux's mac_permissions expects the release "bluetooth" key,
# so Bluetooth had no seinfo and crashed. Point only that policy entry at the APK's (public) certificate.
# keys.conf is edited instead of a product variable so that Soong does not re-analyse the whole tree.
set -euo pipefail
cert="$(cd "$(dirname "$0")/../files" && pwd)/bluetooth-services.x509.pem"
f=system/sepolicy/private/keys.conf
dst=vendor/lineage-priv/keys/blossom-bluetooth.x509.pem
mkdir -p "$(dirname "$dst")"
cp "$cert" "$dst"
if ! grep -q "$dst" "$f"; then
  grep -q '^ALL : \$MAINLINE_BLUETOOTH_SEPOLICY_DEV_CERTIFICATES/bluetooth\.x509\.pem' "$f" \
    || { echo "::error::Bluetooth entry not found in $f"; exit 1; }
  sed -i "s#^ALL : \$MAINLINE_BLUETOOTH_SEPOLICY_DEV_CERTIFICATES/bluetooth\.x509\.pem#ALL : $dst#" "$f"
fi
grep -q "$dst" "$f"
echo "[fixups] sepolicy: bluetooth seinfo uses the Bluetooth APK's certificate"
printf '%s\n' "$f" "$dst" >> "${ROM_ROOT:?}/touch-after-normalize.txt"
