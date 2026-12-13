#!/usr/bin/env bash
# scope: all
# Edits to the blossom device tree that CI applies in the synced tree (so the device_xiaomi_blossom
# repo never has to change for CI). Idempotent and soft: a missing file or an already-edited tree only
# prints a note. Set DT to point at another checkout (the same script is used to commit the edits).
#   1. no FM radio app          (RevampedFMRadio block in device.mk)
#   2. Cromite as the browser   (only where the ROM tree provides a Cromite module; ViaBrowser stays
#                                as the fallback where a branch had it)
#   3. build props + maintainer (BuildDesc next to BuildFingerprint, MAINTAINER, if missing)
#   4. no 32-bit mtkpower power lib (ABI-incompatible with the vendor blob; fix 60 + the stub replace it)
set -euo pipefail
# pixel-14 is Google based (Chrome is the browser): never add Cromite here
export BLOSSOM_NO_CROMITE=1
DT="${DT:-${SRC:?SRC must be set to the source tree}/device/xiaomi/blossom}"
[[ -d "$DT" ]] || { echo "[fix05] $DT missing, skipping"; exit 0; }
python3 -I - "$DT" <<'PY'
import sys, re, glob, os
NO_CROMITE = os.environ.get("BLOSSOM_NO_CROMITE") == "1"   # e.g. Google-based ROMs that ship Chrome
dt = sys.argv[1]
def log(m): print("[fix05]", m)
def rw(path, fn):
    s = open(path).read(); n = fn(s)
    if n != s: open(path, "w").write(n); return True
    return False

# 1 + 4: device.mk
dm = os.path.join(dt, "device.mk")
if os.path.isfile(dm):
    def f(s):
        s = re.sub(r"\n# FM Radio\nPRODUCT_PACKAGES \+= \\\n    RevampedFMRadio\n", "\n", s)
        for t in ("android.hardware.power-service-mediatek:32 \\", "android.hardware.power-V1-ndk.vendor \\"):
            s = "\n".join(l for l in s.split("\n") if l.strip() != t)
        return s
    if rw(dm, f): log("device.mk: FM radio / 32-bit power lib removed")

# 2 + 3: product makefile (*_blossom.mk that holds PRODUCT_NAME)
for pm in sorted(glob.glob(os.path.join(dt, "*_blossom.mk"))):
    s = open(pm).read()
    if "PRODUCT_NAME" not in s: continue
    o = s
    def cromite(fallback=""):
        t = ("# Browser: Cromite, when the tree has it (packages/apps/Cromite from the CI manifest, or vendor/cromite_browser)\n"
             "ifneq ($(wildcard packages/apps/Cromite/Android.bp)$(wildcard vendor/cromite_browser/Android.bp),)\nPRODUCT_PACKAGES += Cromite\n")
        if fallback: t += "else\nPRODUCT_PACKAGES += " + fallback + "\n"
        return t + "endif\n"
    via = re.search(r"\nPRODUCT_PACKAGES \+= \\\n    ViaBrowser\n", s)
    commented = re.search(r"^# PRODUCT_PACKAGES \+= Cromite\n?", s, re.M)
    s = s.replace("ifneq ($(wildcard vendor/cromite_browser/Android.bp),)", "ifneq ($(wildcard packages/apps/Cromite/Android.bp)$(wildcard vendor/cromite_browser/Android.bp),)")
    s = s.replace("# Browser: Cromite, when the ROM tree ships a Cromite module (vendor/cromite_browser)", "# Browser: Cromite, when the tree has it (packages/apps/Cromite from the CI manifest, or vendor/cromite_browser)")
    if NO_CROMITE:
        pass
    elif "wildcard vendor/cromite_browser" not in s and not re.search(r"^PRODUCT_PACKAGES \+= Cromite", s, re.M):
        if via: s = s.replace(via.group(0), "\n" + cromite("ViaBrowser"))
        elif commented: s = s.replace(commented.group(0), cromite())
        else: s = s.rstrip("\n") + "\n\n" + cromite()
    m = re.search(r"BuildFingerprint=Xiaomi/blossom/blossom:(\d+)/([A-Z0-9.]+)/", s)
    if m and "BuildDesc=" not in s:
        def add(k):
            return '%sBuildDesc="blossom-userdebug %s %s 202611 release-keys" \\\n%s%s' % (k.group(1), m.group(1), m.group(2), k.group(1), k.group(2))
        s = re.sub(r"(?m)^([ \t]+)(BuildFingerprint=)", add, s, count=1)
    if not re.search(r"^\w*(MAINTAINER|MASTER)\s*:?=", s, re.M):
        s = s.rstrip("\n") + "\n\n# Maintainer\nMAINTAINER := fiyuu | フィユー\n"
    if s != o: open(pm, "w").write(s); log(os.path.basename(pm) + ": browser / build props / maintainer updated")
log("done")
PY
