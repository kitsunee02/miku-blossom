#!/usr/bin/env bash
# scope: all
# The device tree is Lineage-style (only lineage_blossom). Project Clover builds `clover_<device>`, so derive
# clover_blossom.mk from lineage_blossom.mk when the tree does not ship one, and register it in AndroidProducts.mk.
set -euo pipefail
r=device/xiaomi/blossom
if [[ -f "$r/clover_blossom.mk" ]]; then echo "[fixups] clover_blossom.mk present, nothing to generate"; exit 0; fi
[[ -f "$r/AndroidProducts.mk" && -f "$r/lineage_blossom.mk" ]] || { echo "::error::no lineage_blossom.mk / AndroidProducts.mk to derive clover_blossom.mk from"; exit 1; }
sed -e 's#lineage_blossom#clover_blossom#g' \
    -e 's#vendor/lineage/config/common_full_phone.mk#vendor/clover/config/common_full_phone.mk#' \
    "$r/lineage_blossom.mk" > "$r/clover_blossom.mk"
grep -q "vendor/clover/config/common_full_phone.mk" "$r/clover_blossom.mk" \
  || { echo "::error::generated clover_blossom.mk does not inherit vendor/clover"; exit 1; }
# Maintainer shown by Clover (ro.clover.maintainer, Settings > About)
grep -q '^CLOVER_MAINTAINER' "$r/clover_blossom.mk" || printf '\nCLOVER_MAINTAINER := fiyuu | フィユー\n' >> "$r/clover_blossom.mk"
sed -i 's#lineage_blossom#clover_blossom#g' "$r/AndroidProducts.mk"
echo "[fixups] generated clover_blossom.mk and registered clover_blossom-{user,userdebug,eng}"
