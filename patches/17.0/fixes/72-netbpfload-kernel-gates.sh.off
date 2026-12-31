#!/usr/bin/env bash
# scope: all
# STOCK KERNEL BOOT: NetBpfLoad refuses to run below 5.4 (25Q2) / 5.10 (25Q4) / 5.15 (26Q3, 26Q4) / 6.1 (27Q2) and the
# Make those version gates log-only. (Whether the BPF programs themselves then load on 4.19 is
# NOT handled here: see the hotspot/boot notes in the README.)
set -euo pipefail
python3 -I - <<'PY'
import re
from pathlib import Path
p = Path("packages/modules/Connectivity/bpf/loader/NetBpfLoad.cpp")
if not p.is_file():
    print(f"[fixups] {p} not found, skipping"); raise SystemExit(0)
s = p.read_text(encoding="utf-8")
pat = re.compile(r'(if \(isAtLeast(?:25Q2|25Q4|26Q3|26Q4|27Q2) && !isAtLeastKernelVersion\([^)]*\)\) \{\n\s*ALOGE\([^\n]*\);\n)(\s*)return \d+;\n')
s2, n = pat.subn(lambda m: m.group(1) + m.group(2) + "// fixups: stock-kernel boot, gate is non-fatal\n", s)
if n == 0 and "fixups: stock-kernel boot" in s:
    print("[fixups] NetBpfLoad kernel gates already non-fatal")
elif n == 0:
    print("::warning::NetBpfLoad kernel gates not found (already patched or changed), NOT applied")
else:
    p.write_text(s2, encoding="utf-8"); print(f"[fixups] NetBpfLoad: {n} kernel version gates made non-fatal")
PY
