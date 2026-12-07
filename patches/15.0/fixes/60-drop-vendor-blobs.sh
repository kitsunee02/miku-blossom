#!/usr/bin/env bash
# scope: all
# The vendor repo "fourteen" (Android 11 blobs) ships things Android 14 cannot use:
#  - vendor.mediatek.hardware.mtkpower@1.0-service: its AIDL thread needs the stock
#    android.hardware.power-service-mediatek.so, which is not in the repo. The lib built from
#    hardware/mediatek has another class layout, so the blob segfaults in Power::Power() and
#    restarts every 5 s (camera, perf hints). The device tree already builds the
#    mtkpower@1.2-service.stub, which serves IMtkPower/IMtkPerf instead.
#  - wpa_supplicant / hostapd (HIDL 1.x, Android 11): Android 14 only ships the AIDL ones, and
#    the vendor HIDL rc + vintf fragment overwrite the AOSP AIDL rc, so nothing answers
#    android.hardware.wifi.supplicant.ISupplicant/default. Use the AOSP binaries and rc
#    (WIFI_HIDL_UNIFIED_SUPPLICANT_SERVICE_RC_ENTRY := true is set in BoardConfig.mk).
# Idempotent; does nothing for a vendor repo without these entries (e.g. Udon_v2).
set -euo pipefail
MK="vendor/xiaomi/blossom/blossom-vendor.mk"
[[ -f "$MK" ]] || { echo "[fixups] vendor-blobs: $MK not found, skipping"; exit 0; }
python3 -I - "$MK" <<'PY'
import re, sys
from pathlib import Path
p = Path(sys.argv[1])
lines = p.read_text(encoding="utf-8").split("\n")

copy_pat = re.compile(
    r"proprietary/vendor/(bin/hw/(vendor\.mediatek\.hardware\.mtkpower@1\.0-service|wpa_supplicant|hostapd)"
    r"|etc/init/(vendor\.mediatek\.hardware\.mtkpower@1\.0-service\.rc"
    r"|android\.hardware\.wifi\.supplicant-service\.rc|hostapd\.android\.rc))\s*:")
pkg_pat = re.compile(r"^\s*(wpa_supplicant|android\.hardware\.wifi\.hostapd)\s*\\?\s*$")

out, removed = [], []
for ln in lines:
    if copy_pat.search(ln) or pkg_pat.match(ln):
        removed.append(ln.strip())
        # keep the list well formed when the removed line was the last of a list
        if not ln.rstrip().endswith("\\") and out and out[-1].rstrip().endswith("\\"):
            out[-1] = out[-1].rstrip()[:-1].rstrip()
        continue
    out.append(ln)
if removed:
    p.write_text("\n".join(out), encoding="utf-8")
for r in removed:
    print("[fixups] vendor-blobs: dropped", r.split(":")[0].split("/")[-1].strip(" \\"))
print(f"[fixups] vendor-blobs: {len(removed)} entr{'y' if len(removed)==1 else 'ies'} removed")
PY
