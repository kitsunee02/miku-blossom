#!/usr/bin/env bash
# scope: all
# Magic Portrait has no launcher activity, so ship a tiny launcher app (assets/MagicPortraitLauncher,
# built from source by Soong) that opens it. Needs fix 81. Idempotent.
set -euo pipefail
cd "${SRC:?SRC must be set to the source tree}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SRCDIR="$HERE/../../../assets/MagicPortraitLauncher"
G=vendor/gms
[[ -f "$G/common/common-vendor.mk" ]] || { echo "[fix82] $G layout not found, skipping"; exit 0; }
[[ -d "$SRCDIR" ]] || { echo "::error::[fix82] $SRCDIR missing"; exit 1; }
DEST="$G/common/MagicPortraitLauncher"
mkdir -p "$DEST"
cp -r "$SRCDIR/." "$DEST/"
echo "[fix82] copied launcher sources to $DEST"
if ! grep -q "MagicPortraitLauncher" "$G/common/common-vendor.mk"; then
  printf '\n# Magic Portrait launcher icon (fix 82)\nPRODUCT_PACKAGES += MagicPortraitLauncher\n' >> "$G/common/common-vendor.mk"
  echo "[fix82] common-vendor.mk: MagicPortraitLauncher added"
fi
