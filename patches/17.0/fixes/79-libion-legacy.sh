#!/usr/bin/env bash
# scope: all
# The built libion was the no-op stub (ion_open returns -1), so PowerVR gralloc could not open /dev/ion and
# SurfaceFlinger aborted, although device.mk sets libion legacy_impl. Select the legacy sources unconditionally.
set -euo pipefail
python3 -I - <<'PY'
import re
from pathlib import Path
d = Path("system/memory/libion")
bp = d / "Android.bp"
if not (d / "ion_legacy.c").is_file() or not (d / "include_legacy").is_dir():
    raise SystemExit("::error::system/memory/libion has no legacy ION implementation; libion would be a stub")
t = bp.read_text(encoding="utf-8")
pat = re.compile(r'select\(soong_config_variable\("libion", "legacy_impl"\), \{\s*true: (\[[^\]]*\]),\s*default: \[[^\]]*\],\s*\}\)')
new, n = pat.subn(lambda m: m.group(1), t)
if n == 3:
    bp.write_text(new, encoding="utf-8")
    print("[fixups] libion: legacy ION implementation forced")
elif n == 0 and '"legacy_impl"' not in t and '"ion_legacy.c"' in t:
    print("[fixups] libion: legacy ION already forced")
else:
    raise SystemExit(f"::error::unexpected libion/Android.bp ({n} legacy_impl selects, expected 3)")
PY
