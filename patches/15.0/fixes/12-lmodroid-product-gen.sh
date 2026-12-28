#!/usr/bin/env bash
# scope: all
# The device tree is Lineage-style (only lineage_blossom). LMODroid builds `lmodroid_blossom`, so derive
# lmodroid_blossom.mk from lineage_blossom.mk when the tree does not ship one, and register it in AndroidProducts.mk.
set -euo pipefail
r=device/xiaomi/blossom
if [[ -f "$r/lmodroid_blossom.mk" ]]; then echo "[fixups] lmodroid_blossom.mk present, nothing to generate"; exit 0; fi
[[ -f "$r/AndroidProducts.mk" && -f "$r/lineage_blossom.mk" ]] || { echo "::error::no lineage_blossom.mk / AndroidProducts.mk to derive lmodroid_blossom.mk from"; exit 1; }
sed -e 's#lineage_blossom#lmodroid_blossom#g' \
    -e 's#vendor/lineage/config/common_full_phone.mk#vendor/lmodroid/config/common_full_phone.mk#' \
    "$r/lineage_blossom.mk" > "$r/lmodroid_blossom.mk"
grep -q "vendor/lmodroid/config/common_full_phone.mk" "$r/lmodroid_blossom.mk" \
  || { echo "::error::generated lmodroid_blossom.mk does not inherit vendor/lmodroid/config/common_full_phone.mk"; exit 1; }
sed -i 's#lineage_blossom#lmodroid_blossom#g' "$r/AndroidProducts.mk"
echo "[fixups] generated lmodroid_blossom.mk and registered lmodroid_blossom-{user,userdebug,eng}"
