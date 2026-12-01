#!/usr/bin/env bash
# Sync the selected ROM and local manifest. Sync logs are stored outside the
# Btrfs workspace so they survive an ENOSPC failure.
# Usage: sync.sh [pinned-manifest.xml]
set -Eeuo pipefail
source "$(dirname "$0")/env.sh"

PINNED="${1:-}"
SYNC_LOG_DIR="${RUNNER_TEMP:-/tmp}"
SYNC_LOG="$SYNC_LOG_DIR/repo-sync-stage-${STAGE:-0}.log"
mkdir -p "$SYNC_LOG_DIR" "$SRC"
: > "$SYNC_LOG"

cd "$SRC"

if ! repo init -q --depth=1 --no-clone-bundle --git-lfs --groups="$SYNC_GROUPS" \
  -u "$MANIFEST_URL" -b "$MANIFEST_BRANCH" 2>&1 | tee "$SYNC_LOG"; then
  echo "::error::repo init failed; see $SYNC_LOG"
  exit 1
fi

# Keep concurrent checkout pressure modest on the 4-vCPU hosted runner.
JOBS="${SYNC_JOBS:-4}"
[[ "$JOBS" =~ ^[1-9][0-9]*$ ]] || { echo "SYNC_JOBS must be a positive integer" >&2; exit 2; }
(( JOBS > 4 )) && JOBS=4
SYNC_ARGS=(-g "$SYNC_GROUPS" -c -j"$JOBS" --force-sync --no-clone-bundle --no-tags --optimized-fetch --prune --fail-fast --retry-fetches=3)

echo "[sync] using $JOBS parallel repo jobs; groups=$SYNC_GROUPS; log: $SYNC_LOG"

sync_with_retry() {
  local attempt rc tee_rc attempt_log
  local -a statuses

  for attempt in 1 2 3 4; do
    attempt_log="${SYNC_LOG}.attempt-${attempt}"
    echo "[sync] attempt ${attempt}/4: $*"

    set +e
    "$@" 2>&1 | tee "$attempt_log"
    statuses=("${PIPESTATUS[@]}")
    set -e
    rc="${statuses[0]:-1}"
    tee_rc="${statuses[1]:-1}"
    (( rc == 0 && tee_rc != 0 )) && rc="$tee_rc"
    cp -f "$attempt_log" "$SYNC_LOG" 2>/dev/null || true

    if (( rc == 0 && tee_rc == 0 )); then
      rm -f "$attempt_log"
      return 0
    fi

    if grep -Eqi 'No space left on device|ENOSPC' "$attempt_log" 2>/dev/null; then
      echo "::error::repo sync hit ENOSPC. Stopping retries; inspect $SYNC_LOG and the sync-diagnostics artifact."
      rm -f "$attempt_log"
      return 1
    fi

    echo "::warning::repo sync attempt ${attempt} failed (exit ${rc})"
    rm -f "$attempt_log"
    if [[ "$attempt" == 4 ]]; then
      return "$rc"
    fi
    sleep $((attempt * 60))
  done
}

if [[ -n "$PINNED" ]]; then
  # Pinned manifests already contain local projects and resolved commit SHAs.
  rm -rf .repo/local_manifests
  mkdir -p .repo/manifests
  cp "$PINNED" .repo/manifests/pinned.xml
  sync_cmd=(repo sync -m pinned.xml "${SYNC_ARGS[@]}")
else
  mkdir -p .repo/local_manifests
  cp "$REPO_DIR/manifests/$ROM_VERSION/"*.xml .repo/local_manifests/
  sync_cmd=(repo sync "${SYNC_ARGS[@]}")
fi

sync_with_retry "${sync_cmd[@]}"

if [[ -z "$PINNED" ]]; then
  "$REPO_DIR/scripts/resolve-deps.sh"

  # Roomservice can expand the manifest. Re-sync that expansion before pinning.
  sync_with_retry repo sync "${SYNC_ARGS[@]}"

  repo manifest -r -o "$ROM_ROOT/pinned.xml"
  echo "Pinned manifest written to $ROM_ROOT/pinned.xml"
else
  if [[ "$(realpath "$PINNED")" != "$(realpath -m "$ROM_ROOT/pinned.xml")" ]]; then
    cp "$PINNED" "$ROM_ROOT/pinned.xml"
  fi
fi

du -sh "$SRC" 2>/dev/null || true
df -hT "$ROM_ROOT"
echo "[sync] log saved to $SYNC_LOG"
