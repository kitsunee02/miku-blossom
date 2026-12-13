#!/usr/bin/env bash
# Stage 1 of a fresh build gets a very large disk swap just for Soong's analysis (Android 17 needs >50 GB).
# Once soong_build has written its ninja file and exited, drop that big swapfile and make a small one, so the
# disk space is back for the compile (the workspace image grows into it).
# Usage: shrink-swap.sh <src-dir> [small-swap-gb]    (runs in the background, exits by itself)
set -uo pipefail
SRC="${1:?src dir}"; SMALL_GB="${2:-12}"
SWAP_FILE="${SWAP_FILE:-/mnt/blossom-build.swap}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MAX_WAIT_S="${SHRINK_MAX_WAIT_S:-18000}"
log() { echo "[shrink-swap] $*"; }
start=$(date +%s)
log "waiting for Soong analysis to finish (ninja file under $SRC/out/soong)"
while :; do
  (( $(date +%s) - start > MAX_WAIT_S )) && { log "gave up waiting; leaving swap as is"; exit 0; }
  f="$(ls -t "$SRC"/out/soong/build.*.ninja 2>/dev/null | head -1 || true)"
  if [[ -n "$f" && "$(stat -c %Y "$f")" -ge "$start" ]] && ! pgrep -x soong_build >/dev/null 2>&1; then
    break
  fi
  sleep 10
done
log "analysis done ($(basename "$f")); replacing the big swapfile with ${SMALL_GB} GB"
free -m | sed -n 1,3p
if [[ "${SHRINK_DRY:-0}" == 1 ]]; then log "dry run: would run enable-swap.sh $SMALL_GB"; exit 0; fi
bash "$HERE/enable-swap.sh" "$SMALL_GB" || log "enable-swap failed (continuing)"
log "swap now:"; sudo swapon --show || true
exit 0
