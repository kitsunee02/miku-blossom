#!/usr/bin/env bash
# scope: all
# Avium (android17-qpr2): the Make-built recovery `updater` does not get the exported include dirs of its static libs in
# bootable/deprecated-ota ("'edify/expr.h' file not found"), so add them to the module's LOCAL_C_INCLUDES.
set -euo pipefail
f=bootable/deprecated-ota/updater/Android.mk
[[ -f "$f" ]] || { echo "[fixups] no $f, nothing to do"; exit 0; }
python3 -I - "$f" <<'PY'
import re, sys
from pathlib import Path
p = Path(sys.argv[1]); t = p.read_text(encoding="utf-8")
if "$(LOCAL_PATH)/../edify/include" in t:
    print("[fixups] updater includes already patched"); raise SystemExit(0)
new, n = re.subn(r'(LOCAL_C_INCLUDES := \\\n[ \t]*\$\(LOCAL_PATH\)/include)\n',
                 lambda m: m.group(1) + " \\\n    $(LOCAL_PATH)/../edify/include \\\n    $(LOCAL_PATH)/../applypatch/include\n", t)
if n == 0:
    raise SystemExit("::error::updater LOCAL_C_INCLUDES not found in Android.mk")
p.write_text(new, encoding="utf-8")
print("[fixups] updater: added edify and applypatch include dirs")
PY
# Resumed stages reset source mtimes to 2000; list what differs from the restored out/ so it gets rebuilt.
printf '%s\n' "$f" build/soong/android/proto.go >> "${ROM_ROOT:?}/touch-after-normalize.txt"
