#!/usr/bin/env bash
# scope: all
# GAPPS ROOM for Clover: GApps flashed from recovery need free space in product/system. See the numbers below.
# The reserve counts into the image size, so it must still fit BOARD_MAIN_SIZE (checked below).
# Override with RESERVE_PRODUCT_MIB / RESERVE_SYSTEM_MIB (0 disables that one).
set -uo pipefail
SRC="${SRC:?SRC must be set}"
cd "$SRC"
LIST="${TOUCH_LIST:-${ROM_ROOT:-$SRC/..}/touch-after-normalize.txt}"
BC="device/xiaomi/blossom/BoardConfig.mk"
# The device tree already reserves product 180 MiB / system 400 MiB. Cromite (~309 MiB) lands in product, so a build
# that has it (vanilla) gets product 300 MiB + system 400 MiB; a gms build keeps the device tree values untouched.
CROMITE=0
if [[ -f packages/apps/Cromite/Cromite.apk ]] && (( $(stat -c %s packages/apps/Cromite/Cromite.apk) > 50000000 )) \
   && grep -q "ci: Cromite" device/xiaomi/blossom/device.mk 2>/dev/null; then CROMITE=1; fi
if (( CROMITE )); then DP=300; DS=400; else DP=0; DS=0; fi
PROD="${RESERVE_PRODUCT_MIB:-$DP}"; SYS="${RESERVE_SYSTEM_MIB:-$DS}"
[[ -f "$BC" ]] || { echo "[reserve] $BC not in this tree, skipping"; exit 0; }
BEGIN="# >>> blossom-ci partition reserve"; END="# <<< blossom-ci partition reserve"
python3 -I - "$BC" "$PROD" "$SYS" "$BEGIN" "$END" <<'PY'
import re, sys
bc, prod, sysm, begin, end = sys.argv[1:6]
t = open(bc).read()
t = re.sub(re.escape(begin) + r".*?" + re.escape(end) + r"\n?", "", t, flags=re.S)
lines = []
if int(prod): lines.append(f"BOARD_PRODUCTIMAGE_PARTITION_RESERVED_SIZE := {int(prod) * 1048576}")
if int(sysm): lines.append(f"BOARD_SYSTEMIMAGE_PARTITION_RESERVED_SIZE := {int(sysm) * 1048576}")
if lines:
    if not t.endswith("\n"): t += "\n"
    t += begin + "\n" + "\n".join(lines) + "\n" + end + "\n"
open(bc, "w").write(t)
print("[reserve] " + (", ".join(lines) if lines else "disabled"))
PY
echo "$BC" >> "$LIST"
main="$(sed -n 's/^BOARD_MAIN_SIZE *:= *\([0-9]*\).*/\1/p' "$BC" | head -1)"
echo "[reserve] group limit BOARD_MAIN_SIZE=${main:-?}; check the partition report of the build (used + reserve must fit)"
exit 0
