#!/usr/bin/env bash
# Cumulative build time across resumed runs (best effort, never fails the build).
#   runtime-chain.sh prepare [RESUME_RUN_ID]  stage 1: write seconds spent by earlier runs to
#                                             $RUNNER_TEMP/runtime-chain/prev_total (uploaded as artifact)
#   runtime-chain.sh read                     print that number for the current run (0 if unknown)
# Duration of a run = its run_started_at until its last job finished.
set -uo pipefail
REPO="${GITHUB_REPOSITORY:-}"
DIR="${RUNNER_TEMP:-/tmp}/runtime-chain"

run_seconds() {  # run id -> seconds from run start to last finished job
  local id="$1" start end
  start="$(gh api "repos/$REPO/actions/runs/$id" --jq '.run_started_at // .created_at' 2>/dev/null)" || return 1
  end="$(gh api "repos/$REPO/actions/runs/$id/jobs?per_page=100" --jq '[.jobs[].completed_at // empty] | max // empty' 2>/dev/null)" || return 1
  [[ -n "$start" && -n "$end" ]] || return 1
  echo $(( $(date -u -d "$end" +%s) - $(date -u -d "$start" +%s) ))
}

case "${1:-read}" in
  prepare)
    id="${2:-}"; total=0
    if [[ -n "$id" && -n "$REPO" ]]; then
      dur="$(run_seconds "$id" || echo 0)"
      tmp="$(mktemp -d)"
      prev=0
      if gh run download "$id" --repo "$REPO" -n runtime-chain -D "$tmp" >/dev/null 2>&1 && [[ -f "$tmp/prev_total" ]]; then
        prev="$(tr -dc '0-9' < "$tmp/prev_total")"
      fi
      [[ "$dur" =~ ^[0-9]+$ ]] || dur=0; [[ "$prev" =~ ^[0-9]+$ ]] || prev=0
      total=$(( prev + dur ))
      echo "[runtime] earlier runs: ${prev}s before run $id + ${dur}s in run $id = ${total}s"
    fi
    mkdir -p "$DIR"; echo "$total" > "$DIR/prev_total"
    ;;
  read)
    if [[ -f "$DIR/prev_total" ]]; then tr -dc '0-9' < "$DIR/prev_total"; echo; exit 0; fi
    tmp="$(mktemp -d)"
    if [[ -n "${GITHUB_RUN_ID:-}" && -n "$REPO" ]] \
       && gh run download "$GITHUB_RUN_ID" --repo "$REPO" -n runtime-chain -D "$tmp" >/dev/null 2>&1 \
       && [[ -f "$tmp/prev_total" ]]; then tr -dc '0-9' < "$tmp/prev_total"; echo; else echo 0; fi
    ;;
  *) echo "usage: $0 prepare [run_id] | read" >&2; exit 2 ;;
esac
