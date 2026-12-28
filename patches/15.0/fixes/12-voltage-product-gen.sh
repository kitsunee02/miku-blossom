#!/usr/bin/env bash
# scope: all
# The device tree is Lineage-style (only lineage_blossom). VoltageOS builds `voltage_blossom`, so derive
# voltage_blossom.mk from lineage_blossom.mk when the tree does not ship one, and register it in AndroidProducts.mk.
set -euo pipefail
r=device/xiaomi/blossom
if [[ -f "$r/voltage_blossom.mk" ]]; then echo "[fixups] voltage_blossom.mk present, nothing to generate"; exit 0; fi
[[ -f "$r/AndroidProducts.mk" && -f "$r/lineage_blossom.mk" ]] || { echo "::error::no lineage_blossom.mk / AndroidProducts.mk to derive voltage_blossom.mk from"; exit 1; }
sed -e 's#lineage_blossom#voltage_blossom#g' \
    -e 's#vendor/lineage/config/common_full_phone.mk#vendor/voltage/config/common_full_phone.mk#' \
    "$r/lineage_blossom.mk" > "$r/voltage_blossom.mk"
grep -q "vendor/voltage/config/common_full_phone.mk" "$r/voltage_blossom.mk" \
  || { echo "::error::generated voltage_blossom.mk does not inherit vendor/voltage/config/common_full_phone.mk"; exit 1; }
sed -i 's#lineage_blossom#voltage_blossom#g' "$r/AndroidProducts.mk"
echo "[fixups] generated voltage_blossom.mk and registered voltage_blossom-{user,userdebug,eng}"
