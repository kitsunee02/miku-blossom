#!/usr/bin/env bash
# scope: all
# GAPPS ROOM: the images are built exactly as big as their content (2-3 MiB free), so a GApps zip flashed from
# recovery (NikGapps, BitGapps) has nowhere to put its files. Reserve free space inside product and system.
# The reserve counts into the image size, so it must still fit BOARD_MAIN_SIZE (checked below).
# Override with RESERVE_PRODUCT_MIB / RESERVE_SYSTEM_MIB (0 disables that one).
set -uo pipefail
SRC="${SRC:?SRC must be set}"
LIST="${TOUCH_LIST:-${ROM_ROOT:-$SRC/..}/touch-after-normalize.txt}"
BC="device/xiaomi/blossom/BoardConfig.mk"
PROD="${RESERVE_PRODUCT_MIB:-600}"; SYS="${RESERVE_SYSTEM_MIB:-400}"
cd "$SRC"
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
# sanity: base content of the last good build was 3485847552 bytes, group limit comes from the board file
main="$(sed -n 's/^BOARD_MAIN_SIZE *:= *\([0-9]*\).*/\1/p' "$BC" | head -1)"
if [[ -n "$main" ]]; then
  total=$((3485847552 + (PROD + SYS) * 1048576))
  if (( total > main )); then echo "::warning::reserve: ${total} bytes (last build + reserve) may exceed BOARD_MAIN_SIZE ${main}"
  else echo "[reserve] estimated total $((total / 1048576)) MiB of $((main / 1048576)) MiB group: fits"; fi
fi
exit 0
