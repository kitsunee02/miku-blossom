#!/usr/bin/env bash
# scope: all
# The MediaTek camera HAL blob libudf.so links against the non-const Elf::GetRelPc(); Android 17 only has
# the const one, so camerahalserver could not start. Export both.
set -euo pipefail
h=system/unwinding/libunwindstack/include/unwindstack/Elf.h
c=system/unwinding/libunwindstack/Elf.cpp
python3 -I - "$h" "$c" <<'PY'
import re, sys
from pathlib import Path
h, c = Path(sys.argv[1]), Path(sys.argv[2])
t = h.read_text(encoding="utf-8")
if "blossom: non-const overload" in t:
    print("[fixups] unwindstack already patched"); raise SystemExit(0)
m = re.search(r"^([ \t]*)(?:\[\[nodiscard\]\]\s+)?uint64_t\s+GetRelPc\(uint64_t\s+\w+,\s*MapInfo\s*\*\s*\w*\)\s*const\s*;[^\n]*\n", t, re.M)
if not m:
    print("\n".join(l for l in t.splitlines() if "RelPc" in l))
    raise SystemExit("::error::const Elf::GetRelPc(uint64_t, MapInfo*) not found in Elf.h")
ind = m.group(1)
h.write_text(t[:m.end()] + f"{ind}// blossom: non-const overload for MediaTek libudf.so\n"
             f"{ind}uint64_t GetRelPc(uint64_t pc, MapInfo* map_info);\n" + t[m.end():], encoding="utf-8")
c.write_text(c.read_text(encoding="utf-8") + """
namespace unwindstack {
// blossom: symbol needed by MediaTek libudf.so
uint64_t Elf::GetRelPc(uint64_t pc, MapInfo* map_info) {
  return static_cast<const Elf*>(this)->GetRelPc(pc, map_info);
}
}  // namespace unwindstack
""", encoding="utf-8")
print("[fixups] unwindstack: added non-const Elf::GetRelPc")
PY
printf '%s\n' "$h" "$c" >> "${ROM_ROOT:?}/touch-after-normalize.txt"
