#!/usr/bin/env bash
# scope: all
# The MediaTek vendor sepolicy references the "iso9660" type, which AOSP 14 sepolicy no longer
# defines ("unknown type iso9660" in vendor_sepolicy.cil.raw / recovery_sepolicy.cil).
# A resumed build re-syncs the PINNED manifest, so a fix pushed to the sepolicy branch later is
# not picked up; strip the lines here instead. Soft and idempotent.
set -euo pipefail
n=0
while IFS= read -r f; do
  if grep -q 'iso9660' "$f"; then
    sed -i '/iso9660/d' "$f"
    echo "[fixups] removed iso9660 lines from $f"; n=$((n+1))
  fi
done < <(find device/mediatek -path '*sepolicy*' -type f \( -name '*.te' -o -name 'genfs_contexts' -o -name 'file_contexts' \) 2>/dev/null)
echo "[fixups] iso9660: $n file(s) changed"
# A resumed build restores out/ from the artifact: ninja then keeps the stale generated policy
# (.conf/.cil still contain iso9660, same error line as before). Drop the generated sepolicy
# intermediates so they are rebuilt from the cleaned sources.
if (( n > 0 )) && [[ -d out/soong/.intermediates/system/sepolicy ]]; then
  rm -rf out/soong/.intermediates/system/sepolicy
  echo "[fixups] iso9660: dropped stale generated sepolicy intermediates"
fi
