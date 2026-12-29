#!/usr/bin/env bash
# scope: all
# libshim_vtservice (device tree, system_ext, 32-bit) lists libaudioclient_headers, which Avium's android17-qpr2 resolves to the
# *vendor* variant (android.media.audio.common.types-V5) while libmedia_headers/libaudioclient bring the core V6:
# "depends on multiple versions of the same aidl_interface". libaudioclient (shared_libs) already exports the AudioTrack.h
# headers, so drop the explicit header_libs entry.
set -euo pipefail
f=device/xiaomi/blossom/libshims/Android.bp
[[ -f "$f" ]] || { echo "[fixups] no $f, nothing to do"; exit 0; }
python3 -I - "$f" <<'PY'
import re, sys
from pathlib import Path
p = Path(sys.argv[1]); t = p.read_text(encoding="utf-8")
m = re.search(r'(cc_library_shared\s*\{\s*name:\s*"libshim_vtservice".*?\n\})', t, re.S)
if not m:
    print("[fixups] libshim_vtservice not found, nothing to do"); raise SystemExit(0)
blk = m.group(1)
new = re.sub(r'\n\s*"libaudioclient_headers",', '', blk)
if new == blk:
    print("[fixups] libshim_vtservice has no libaudioclient_headers, nothing to do"); raise SystemExit(0)
p.write_text(t.replace(blk, new), encoding="utf-8")
print("[fixups] libshim_vtservice: dropped libaudioclient_headers (vendor V5 / core V6 AIDL clash)")
PY
