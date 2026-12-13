#!/usr/bin/env bash
# scope: all
# The 16.0 device tree is Lineage-style (only lineage_blossom). Bliss needs a bliss_blossom product,
# so generate it from lineage_blossom.mk when the device tree does not ship one.
set -euo pipefail
r=device/xiaomi/blossom
[[ -f "$r/AndroidProducts.mk" && -f "$r/lineage_blossom.mk" ]] || { [[ -f "$r/bliss_blossom.mk" ]] && echo "[fixups] bliss_blossom.mk present" || echo "::warning::no lineage_blossom.mk to derive bliss_blossom.mk from"; exit 0; }
if [[ -f "$r/bliss_blossom.mk" ]]; then echo "[fixups] bliss_blossom.mk present, nothing to generate"; exit 0; fi
sed -e 's#lineage_blossom#bliss_blossom#g' \
    -e 's#vendor/lineage/config/common_full_phone.mk#vendor/bliss/config/common_full_phone.mk#' \
    "$r/lineage_blossom.mk" > "$r/bliss_blossom.mk"
sed -i 's#lineage_blossom#bliss_blossom#g' "$r/AndroidProducts.mk"
grep -q "vendor/bliss/config/common_full_phone.mk" "$r/bliss_blossom.mk" \
  || { echo "::error::generated bliss_blossom.mk does not inherit vendor/bliss"; exit 1; }
echo "[fixups] generated bliss_blossom.mk and registered bliss_blossom-{user,userdebug,eng}"
