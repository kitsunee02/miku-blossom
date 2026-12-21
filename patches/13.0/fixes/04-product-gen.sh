#!/usr/bin/env bash
# scope: all
# The device tree is Lineage-style (lineage_blossom only). Build $ROM_PRODUCT: derive its makefile from
# lineage_blossom.mk, point it at $ROM_VENDOR_DIR/config/common_full_phone.mk and register it in AndroidProducts.mk.
set -euo pipefail
r=device/xiaomi/blossom
P="${ROM_PRODUCT:?ROM_PRODUCT must be set}"; V="${ROM_VENDOR_DIR:?ROM_VENDOR_DIR must be set}"
if [[ -f "$r/$P.mk" ]]; then echo "[fixups] $P.mk present, nothing to generate"; exit 0; fi
[[ -f "$r/AndroidProducts.mk" && -f "$r/lineage_blossom.mk" ]] || { echo "::error::no lineage_blossom.mk / AndroidProducts.mk to derive $P.mk from"; exit 1; }
[[ -f "$V/config/common_full_phone.mk" ]] || { echo "::error::$V/config/common_full_phone.mk missing"; exit 1; }
sed -e "s#lineage_blossom#$P#g" -e "s#vendor/lineage/config/common_full_phone.mk#$V/config/common_full_phone.mk#" \
    "$r/lineage_blossom.mk" > "$r/$P.mk"
python3 -I - "$r/AndroidProducts.mk" "$P" <<'PY'
import sys
p, prod = sys.argv[1], sys.argv[2]
t = open(p).read()
if f"{prod}.mk" not in t:
    t = t.replace("$(LOCAL_DIR)/lineage_blossom.mk", f"$(LOCAL_DIR)/lineage_blossom.mk \\\n    $(LOCAL_DIR)/{prod}.mk", 1)
for kind in ("user", "userdebug", "eng"):
    if f"{prod}-{kind}" not in t:
        t = t.replace(f"lineage_blossom-{kind}", f"lineage_blossom-{kind} \\\n    {prod}-{kind}", 1)
open(p, "w").write(t)
PY
echo "[fixups] generated $r/$P.mk and registered it"
