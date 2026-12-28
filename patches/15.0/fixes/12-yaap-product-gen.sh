#!/usr/bin/env bash
# scope: all
# The device tree is Lineage-style (only lineage_blossom). YAAP builds `yaap_blossom`, so derive
# yaap_blossom.mk from lineage_blossom.mk when the tree does not ship one, and register it in AndroidProducts.mk.
set -euo pipefail
r=device/xiaomi/blossom
if [[ -f "$r/yaap_blossom.mk" ]]; then echo "[fixups] yaap_blossom.mk present, nothing to generate"; exit 0; fi
[[ -f "$r/AndroidProducts.mk" && -f "$r/lineage_blossom.mk" ]] || { echo "::error::no lineage_blossom.mk / AndroidProducts.mk to derive yaap_blossom.mk from"; exit 1; }
sed -e 's#lineage_blossom#yaap_blossom#g' \
    -e 's#vendor/lineage/config/common_full_phone.mk#vendor/yaap/config/common_full_phone.mk#' \
    "$r/lineage_blossom.mk" > "$r/yaap_blossom.mk"
grep -q "vendor/yaap/config/common_full_phone.mk" "$r/yaap_blossom.mk" \
  || { echo "::error::generated yaap_blossom.mk does not inherit vendor/yaap/config/common_full_phone.mk"; exit 1; }
sed -i 's#lineage_blossom#yaap_blossom#g' "$r/AndroidProducts.mk"
echo "[fixups] generated yaap_blossom.mk and registered yaap_blossom-{user,userdebug,eng}"
