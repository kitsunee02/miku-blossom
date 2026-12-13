#!/usr/bin/env bash
# Runs every fix in fixes/ (in name order) from the source root.
# Each fix has a "# scope:" line: all = every build, nogms = skipped for the gms variant
# (WITH_GMS=true). Skip fixes by number with
# SKIP_FIXES="30 40" (env var or the workflow environment).
set -euo pipefail
cd "${SRC:?SRC must be set to the source tree}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

is_gms=0
[[ "${WITH_GMS:-}" == "true" ]] && is_gms=1
echo "[fixups] flavor=${BUILD_FLAVOR:-vanilla} gms=$is_gms"

for f in "$HERE"/fixes/*.sh; do
  [[ -f "$f" ]] || continue
  name="$(basename "$f")"
  scope="$(sed -n 's/^# scope: *//p' "$f" | head -1)"; scope="${scope:-all}"
  if [[ " ${SKIP_FIXES:-} " == *" ${name%%-*} "* ]]; then echo "[fixups] skip $name (SKIP_FIXES)"; continue; fi
  if [[ "$scope" == "nogms" && $is_gms == 1 ]]; then echo "[fixups] skip $name (not for gms builds)"; continue; fi
  echo "[fixups] run  $name"
  bash "$f"
done
