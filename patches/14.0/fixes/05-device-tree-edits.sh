#!/usr/bin/env bash
# scope: all
# Edits to the blossom device tree that CI applies in the synced tree, so the device_xiaomi_blossom
# repo (branch lineage-21) never has to change for CI. Every edit is idempotent and soft (a missing
# file or line only prints a note). Add further `edit_*` calls here for new tree changes.
set -euo pipefail
cd "${SRC:?SRC must be set to the source tree}"
DT=device/xiaomi/blossom
[[ -d "$DT" ]] || { echo "[fix05] $DT missing, skipping"; exit 0; }

# Remove whole lines from a file when they match a fixed string (exact line, ignoring spaces).
drop_line() {  # file text
  local f="$1" t="$2"
  [[ -f "$f" ]] || { echo "[fix05] $f missing"; return 0; }
  python3 -I - "$f" "$t" <<'PY'
import sys
f,t=sys.argv[1],sys.argv[2]
lines=open(f).read().split('\n')
out=[l for l in lines if l.strip()!=t]
if len(out)!=len(lines):
    open(f,'w').write('\n'.join(out)); print(f"[fix05] removed '{t}' from {f}")
PY
}

# The 32-bit power HAL built from hardware/mediatek is ABI-incompatible with the vendor
# mtkpower@1.0-service blob (SIGSEGV in Power::Power(), crash loop). fix 60 drops that blob and the
# stub mtkpower@1.2-service replaces it, so the power lib must not be built/installed.
drop_line "$DT/device.mk" 'android.hardware.power-service-mediatek:32 \'
drop_line "$DT/device.mk" 'android.hardware.power-V1-ndk.vendor \'
echo "[fix05] done"
