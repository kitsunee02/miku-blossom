#!/usr/bin/env bash
# scope: all
# Clover 15 Settings shows the maintainer in Settings > About > "Device Maintainer", but the text is the fixed string
# clover_maintainer_summary ("Unknown"); nothing reads a property or CLOVER_MAINTAINER. Take the name from the device
# tree (CLOVER_MAINTAINER in clover_blossom.mk, or MAINTAINER in lineage_blossom.mk) and write it into that string.
set -euo pipefail
dt=device/xiaomi/blossom
f=packages/apps/Settings/res/values/clover_strings.xml
[[ -f "$f" ]] || { echo "[fixups] $f not present, skipping"; exit 0; }
name=""
for mk in "$dt/clover_blossom.mk" "$dt/lineage_blossom.mk"; do
  [[ -f "$mk" ]] || continue
  name=$(sed -nE 's/^(CLOVER_MAINTAINER|MAINTAINER)[[:space:]]*:?=[[:space:]]*(.*[^[:space:]])[[:space:]]*$/\2/p' "$mk" | head -n1)
  [[ -n "$name" ]] && break
done
[[ -n "$name" ]] || { echo "[fixups] no maintainer name found in the device tree, leaving Settings as is"; exit 0; }
esc=$(printf '%s' "$name" | sed -e 's/&/\&amp;/g' -e 's/</\&lt;/g' -e 's/>/\&gt;/g' -e "s/'/\\\\'/g")
sed -i -E "s#(<string name=\"clover_maintainer_summary\">)[^<]*(</string>)#\1${esc}\2#" "$f"
grep -q ">${esc}</string>" "$f" || { echo "::error::could not set clover_maintainer_summary in $f"; exit 1; }
echo "[fixups] Settings maintainer -> $name"
