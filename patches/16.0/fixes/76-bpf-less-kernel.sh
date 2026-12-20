#!/usr/bin/env bash
# scope: all
# STOCK KERNEL BOOT (4.19): netbpfload/bpfloader, netd, the connectivity mainline module and
# libprocessgroup assume a kernel with modern BPF and abort (or reboot, via reboot_on_failure) when
# programs/maps cannot be loaded. Apply the BPF-less patch set from techyminati/fuck-bpf (Android 16
# QPR2, boots 4.19) as far as it still applies to this tree. Each patch is all-or-nothing (dry run
# first, fuzz 3), never fails the build, and reports what it skipped. Source: extras/bpf-less/ (22 patches, all verified on a runner for Clover 16 QPR2).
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

# Pretend to be on a newer kernel for the BPF loader (replaces fuck-bpf system/bpf 0001): Lineage's system/bpf reads
# ro.bpf.kver_override. Override the value with BPF_KVER_OVERRIDE, set it empty to skip.
KV="${BPF_KVER_OVERRIDE-5.10.209}"
MK="$SRC/device/xiaomi/blossom/device.mk"
if [[ -n "$KV" && -f "$MK" ]]; then
  if grep -q "ro.bpf.kver_override" "$MK"; then
    echo "[bpf-less] ro.bpf.kver_override already in device.mk"
  else
    printf '\n# ci: BPF-less stock kernel\nPRODUCT_SYSTEM_PROPERTIES += ro.bpf.kver_override=%s\n' "$KV" >> "$MK"
    echo "device/xiaomi/blossom/device.mk" >> "$LIST"
    echo "[bpf-less] ro.bpf.kver_override=$KV added to device.mk"
  fi
else
  echo "[bpf-less] kver override skipped (device.mk missing or BPF_KVER_OVERRIDE empty)"
fi
echo "[bpf-less] summary: applied=$applied already=$already skipped=$skipped projects-missing=$missing_proj"
exit 0
