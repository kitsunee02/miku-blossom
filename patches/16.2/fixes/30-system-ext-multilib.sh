#!/usr/bin/env bash
# scope: nogms
# Bliss generates system_ext from PRODUCT_COPY_FILES through soong fsgen; libs shipped in both
# lib/ and lib64/ collide ("packaging conflict at lib64/..."). Make them multilib modules, only for libs that exist in both and have no module yet.
# Skipped for gms builds (the GMS telephony suite replaces these radio/dmc libs).
set -euo pipefail
python3 -I - <<'PY'
import re
from pathlib import Path

d = Path("vendor/xiaomi/blossom")
bp, mk = d / "Android.bp", d / "blossom-vendor.mk"
for f in (bp, mk):
    if not f.is_file():
        print(f"[fixups] {f} not found, skipping"); raise SystemExit(0)

libs = ["vendor.mediatek.hardware.dmc@1.1",
        "vendor.mediatek.hardware.dmc@1.2",
        "vendor.mediatek.hardware.mtkradioex@2.0"]

b = bp.read_text(encoding="utf-8")
m = mk.read_text(encoding="utf-8")
added = []
for lib in libs:
    name = lib + ".system_ext"
    if f'name: "{name}"' in b:
        continue
    have = [a for a in ("lib", "lib64") if (d / f"proprietary/system_ext/{a}/{lib}.so").is_file()]
    if len(have) < 2:
        print(f"[fixups] {lib}: not shipped in both lib and lib64, skipping")
        continue
    if f"proprietary/system_ext/lib64/{lib}.so" in b:
        print(f"[fixups] {lib}: vendor already has a multilib module, skipping")
        continue
    b += f'''
cc_prebuilt_library_shared {{
\tname: "{name}",
\tstem: "{lib}",
\towner: "xiaomi",
\tstrip: {{ none: true, }},
\ttarget: {{
\t\tandroid_arm: {{ srcs: ["proprietary/system_ext/lib/{lib}.so"], }},
\t\tandroid_arm64: {{ srcs: ["proprietary/system_ext/lib64/{lib}.so"], }},
\t}},
\tcompile_multilib: "both",
\tcheck_elf_files: false,
\tprefer: true,
\tsystem_ext_specific: true,
}}
'''
    added.append(name)

pat = re.compile(r'^[^\n]*proprietary/system_ext/lib(?:64)?/(?:%s)\.so:[^\n]*\n' %
                 "|".join(re.escape(l) for l in libs), re.M)
m, n = pat.subn("", m)
if added:
    m = m.rstrip("\n") + "\n\nPRODUCT_PACKAGES += \\\n" + \
        " \\\n".join("    " + a for a in added) + "\n"
bp.write_text(b, encoding="utf-8")
mk.write_text(m, encoding="utf-8")
print(f"[fixups] system_ext multilib: added {len(added)} modules, removed {n} copy lines")
PY
