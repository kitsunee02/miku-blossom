#!/usr/bin/env bash
# scope: all
# Android 17 cameraserver registers a binder "frozen state" callback for every listener. The 4.19 binder
# has no freeze notifications (-ENOSYS), so registration of the listener failed and the boot looped.
set -euo pipefail
f=frameworks/av/services/camera/libcameraservice/CameraService.cpp
python3 -I - "$f" <<'PY'
import sys
from pathlib import Path
p = Path(sys.argv[1]); t = p.read_text(encoding="utf-8")
if "blossom: kernel without freeze notifications" in t:
    print("[fixups] camera freeze already patched"); raise SystemExit(0)
old = "ret = remoteBinder->addFrozenStateChangeCallback(mFrozenCallback);"
if t.count(old) != 1:
    raise SystemExit("::error::CameraService freeze callback line not found")
new = """// blossom: kernel without freeze notifications (4.19) - not fatal.
        if (remoteBinder->addFrozenStateChangeCallback(mFrozenCallback) != NO_ERROR) {
            ALOGW("ServiceListener: frozen state callback unavailable on this kernel");
        }"""
p.write_text(t.replace(old, new), encoding="utf-8")
print("[fixups] cameraserver: freeze callback failure is no longer fatal")
PY
printf '%s\n' "$f" >> "${ROM_ROOT:?}/touch-after-normalize.txt"
