#!/usr/bin/env bash
# scope: all
# STOCK KERNEL BOOT: product flags added to the synced device tree (no device-tree commit needed).
#  - OVERRIDE_ENABLE_UFFD_GC := false  (ART userfaultfd GC needs CONFIG_USERFAULTFD, off on 4.19)
#  - libui legacy gralloc soong config, only if this Bliss tree has that knob
#  - cpustatsd service disabled (asks for Linux 5.9+ capabilities), only if the service exists
set -euo pipefail
dt=device/xiaomi/blossom
[[ -f "$dt/device.mk" && -f "$dt/BoardConfig.mk" ]] || { echo "[fixups] device tree not found, skipping"; exit 0; }

add_block() {  # file marker text
  if grep -qF "$2" "$1"; then echo "[fixups] $(basename "$1"): $2 already present"; return; fi
  printf '\n# %s\n%s\n' "$2" "$3" >> "$1"; echo "[fixups] $(basename "$1"): added $2"
}

if grep -q "^OVERRIDE_ENABLE_UFFD_GC" "$dt/device.mk"; then echo "[fixups] UFFD GC already overridden by the device tree"
else add_block "$dt/device.mk" "ci: stock kernel UFFD GC off" "OVERRIDE_ENABLE_UFFD_GC := false"; fi

if grep -q "legacy_gralloc" frameworks/native/libs/ui/Android.bp 2>/dev/null; then
  add_block "$dt/BoardConfig.mk" "ci: libui legacy gralloc" $'SOONG_CONFIG_NAMESPACES += libui\nSOONG_CONFIG_libui += legacy_gralloc\nSOONG_CONFIG_libui_legacy_gralloc := true'
else echo "[fixups] libui has no legacy_gralloc option in this tree, skipping"; fi

python3 -I - <<'PY'
import re, subprocess
files = subprocess.run(["grep","-rl","--include=*.rc","service cpustatsd ","system","frameworks","packages","vendor/bliss"],
                       capture_output=True, text=True).stdout.split()
if not files:
    print("[fixups] no cpustatsd service in this tree, skipping")
for f in files:
    s = open(f, encoding="utf-8").read()
    m = re.search(r'^service cpustatsd [^\n]*\n((?:[ \t]+[^\n]*\n)*)', s, re.M)
    if not m or re.search(r'^[ \t]+disabled\b', m.group(1), re.M):
        print(f"[fixups] {f}: cpustatsd already disabled or not parsed"); continue
    s = s[:m.end(0)] + "    disabled\n" + s[m.end(0):]
    open(f, "w", encoding="utf-8").write(s); print(f"[fixups] {f}: cpustatsd disabled")
PY
