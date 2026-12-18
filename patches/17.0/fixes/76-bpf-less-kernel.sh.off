#!/usr/bin/env bash
# scope: all
# STOCK KERNEL BOOT (4.19.127): netbpfload/bpfloader, netd, the connectivity mainline module and
# libprocessgroup assume a kernel with modern BPF and abort (or reboot, via reboot_on_failure) when
# programs/maps cannot be loaded. Apply the BPF-less patch set from techyminati/fuck-bpf (Android 16
# QPR2, boots 4.19) as far as it still applies to this tree. Each patch is all-or-nothing (dry run
# first, fuzz 3), never fails the build, and reports what it skipped. Source: extras/bpf-less/.
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="${REPO_DIR:-$(cd "$HERE/../../.." && pwd)}"
SRC="${SRC:?SRC must be set}"
PDIR="$REPO_DIR/extras/bpf-less"
LIST="${TOUCH_LIST:-${ROM_ROOT:-$SRC/..}/touch-after-normalize.txt}"
MARK="${ROM_ROOT:-$SRC/..}/bpf-less.applied"
[[ -d "$PDIR" ]] || { echo "[bpf-less] $PDIR missing, skipping"; exit 0; }
cd "$SRC"
applied=0; already=0; skipped=0; missing_proj=0
while IFS= read -r project; do
  rel="${project#$PDIR/}"
  if [[ ! -d "$SRC/$rel" ]]; then echo "[bpf-less] project $rel not in this tree, skipping its patches"; missing_proj=$((missing_proj + 1)); continue; fi
  while IFS= read -r p; do
    name="$rel/$(basename "$p")"
    if grep -qxF "$name" "$MARK" 2>/dev/null; then
      echo "[bpf-less] already applied (marker): $name"; already=$((already + 1)); continue
    fi
    if patch -p1 -F3 -s -f --dry-run -d "$SRC/$rel" < "$p" >/dev/null 2>&1; then
      patch -p1 -F3 -s -f -d "$SRC/$rel" < "$p" >/dev/null 2>&1
      grep -E '^\+\+\+ b/' "$p" | sed -E 's#^\+\+\+ b/##; s#\t.*##' | while read -r f; do
        [[ "$f" == /dev/null ]] || echo "$rel/$f" >> "$LIST"
      done
      echo "$name" >> "$MARK"
      echo "[bpf-less] applied: $name"; applied=$((applied + 1))
    else
      echo "::warning::bpf-less: $name does not apply to this tree, skipped"; skipped=$((skipped + 1))
    fi
  done < <(find "$project" -maxdepth 1 -name '*.patch' | sort)
done < <(find "$PDIR" -type d | sort | while read -r d; do ls "$d"/*.patch >/dev/null 2>&1 && echo "$d"; done)

# Hand-ported pieces (patterns checked against this tree; a miss only warns).
python3 -I - "$SRC" "$LIST" <<'PY'
import sys, re
from pathlib import Path
src, lst = Path(sys.argv[1]), sys.argv[2]
def edit(rel, old, new, what):
    f = src / rel
    if not f.is_file():
        print(f"[bpf-less] {rel} not found, skipping ({what})"); return
    t = f.read_text(encoding="utf-8")
    if new in t:
        print(f"[bpf-less] {what}: already applied"); return
    if t.count(old) != 1:
        print(f"::warning::bpf-less: {what}: pattern not found in {rel}, NOT applied"); return
    f.write_text(t.replace(old, new), encoding="utf-8")
    open(lst, "a").write(rel + "\n")
    print(f"[bpf-less] {what}: applied")
# netd must survive failed BPF init (fuck-bpf 0003): log instead of abort()
edit("packages/modules/Connectivity/bpf/netd/NetdUpdatable.cpp",
     '        LOG(ERROR) << __func__ << ": Failed: " << ret.error().message();\n        abort();\n',
     '        LOG(ERROR) << __func__ << ": Failed: " << ret.error().message();\n        // fixups: stock kernel, BPF init failure is non-fatal\n',
     "netd BPF init failure non-fatal")
# 25Q2 kernel gate in netd BpfHandler (fuck-bpf 0010 subset): warn instead of failing init
edit("packages/modules/Connectivity/bpf/netd/BpfHandler.cpp",
     '        return Error() << "25Q2+ platform with kernel version < 5.4.0 is unsupported";\n',
     '        ALOGW("25Q2+ platform with kernel version < 5.4.0 (fixups: continuing)");\n',
     "BpfHandler 5.4 gate non-fatal")
# bpfloader.rs: report kernel 5.10.209 (fuck-bpf system/bpf 0001, hand-ported: the upstream hunk does not fit A17)
edit("system/bpf/loader/bpfloader.rs",
     '    Ok(kver(major, minor, sub))\n}\n\nfn set_skip_loading',
     '    let _ = (major, minor, sub);\n    Ok(kver(5, 10, 209)) // fixups: spoof 5.10 for BPF-less stock kernel\n}\n\nfn set_skip_loading',
     "bpfloader kernel_version spoof 5.10")
# the qtaguid fallback parser (Connectivity 0008) uses fopen/sscanf/strcmp: make sure the headers are there
edit("packages/modules/Connectivity/service-t/jni/com_android_server_net_NetworkStatsService.cpp",
     '#include <inttypes.h>\n#include <jni.h>\n',
     '#include <inttypes.h>\n#include <stdio.h>\n#include <string.h>\n#include <jni.h>\n',
     "NetworkStats JNI stdio/string includes")
PY
echo "[bpf-less] summary: applied=$applied already=$already skipped=$skipped projects-missing=$missing_proj"
exit 0
