#!/usr/bin/env bash
# scope: all
# hardware/mediatek's AIDL thermal HAL uses std::adjacent_find without including <algorithm>; newer libc++ no longer
# pulls it in transitively ("no member named 'adjacent_find' in namespace 'std'").
set -euo pipefail
f=hardware/mediatek/aidl/thermal/utils/thermal_info.cpp
[[ -f "$f" ]] || { echo "[fixups] no $f, nothing to do"; exit 0; }
if grep -q '^#include <algorithm>' "$f"; then echo "[fixups] thermal_info.cpp already includes <algorithm>"; exit 0; fi
sed -i '0,/^#include/s//#include <algorithm>\n#include/' "$f"
grep -q '^#include <algorithm>' "$f" || { echo "::error::could not add <algorithm> to $f"; exit 1; }
echo "[fixups] thermal_info.cpp: added #include <algorithm>"
