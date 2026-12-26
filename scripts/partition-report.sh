#!/usr/bin/env bash
# Size of every dynamic-partition image vs. the super group limit, so you can tell whether
# NikGapps / BitGapps still fit. Prints to the log and to the job summary; writes a text copy.
# Usage: partition-report.sh [product_out_dir] [report_file]
set -uo pipefail
PO="${1:-${SRC:-.}/out/target/product/${DEVICE:-blossom}}"
OUTF="${2:-}"
LIMIT="${MAIN_LIMIT:-}"
if [[ -z "$LIMIT" ]]; then
  for bc in "${SRC:-.}/device/xiaomi/blossom/BoardConfig.mk"; do
    [[ -f "$bc" ]] && LIMIT="$(sed -n 's/^BOARD_MAIN_SIZE *:= *\([0-9]\+\).*/\1/p' "$bc" | head -1)"
  done
fi
LIMIT="${LIMIT:-4827643904}"
mib() { awk -v b="$1" 'BEGIN{printf "%.1f", b/1048576}'; }
report() {
  echo "Partition sizes in $PO"
  printf '%-14s %14s %10s   %s\n' image bytes MiB "filesystem (used / free inside the image)"
  total=0
  for p in system system_ext product vendor odm vendor_dlkm system_dlkm; do
    f="$PO/$p.img"; [[ -f "$f" ]] || continue
    s=$(stat -c %s "$f"); total=$((total + s))
    fsinfo=""
    if command -v dumpe2fs >/dev/null 2>&1; then
      h="$(dumpe2fs -h "$f" 2>/dev/null)"
      bc=$(awk -F: '/^Block count:/{gsub(/ /,"",$2);print $2}' <<<"$h"); fb=$(awk -F: '/^Free blocks:/{gsub(/ /,"",$2);print $2}' <<<"$h"); bs=$(awk -F: '/^Block size:/{gsub(/ /,"",$2);print $2}' <<<"$h")
      if [[ -n "$bc" && -n "$fb" && -n "$bs" ]]; then fsinfo="ext4: used $(mib $(( (bc - fb) * bs ))) MiB / free $(mib $((fb * bs))) MiB"; fi
    fi
    printf '%-14s %14s %10s   %s\n' "$p.img" "$s" "$(mib "$s")" "$fsinfo"
  done
  free=$((LIMIT - total))
  echo "TOTAL          $total bytes ($(mib "$total") MiB)"
  echo "LIMIT          $LIMIT bytes ($(mib "$LIMIT") MiB)  [BOARD_MAIN_SIZE, the super group]"
  if (( free >= 0 )); then echo "FITS: $free bytes ($(mib "$free") MiB) left in the super group for GApps or other additions"
  else echo "TOO BIG by $((-free)) bytes ($(mib $((-free))) MiB)"; fi
  echo "(ROM zip size is separate; this is what the images take on the phone)"
}
txt="$(report)"
echo "$txt"
[[ -n "$OUTF" ]] && echo "$txt" > "$OUTF"
if [[ -n "${GITHUB_STEP_SUMMARY:-}" ]]; then { echo '### Partition sizes'; echo '```'; echo "$txt"; echo '```'; } >> "$GITHUB_STEP_SUMMARY"; fi
exit 0
