#!/usr/bin/env bash
set -Eeuo pipefail

MODE="${1:-success}"
source "$(dirname "$0")/env.sh"
ROM_NAME="${ROM_NAME:-ROM}"
ROM_ROOT="${ROM_ROOT:-/home/runner/rom}"
RELEASE_DIR="$ROM_ROOT/release"
API_BASE="http://127.0.0.1:8081"
MAX_PART_BYTES="1950000000"   # Existing kitsunee02_bot conservative per-file limit.
API_PID=""
API_READY=0
API_DATA="${RUNNER_TEMP:-/tmp}/telegram-bot-api-data-${GITHUB_RUN_ID:-local}"
API_TMP="${RUNNER_TEMP:-/tmp}/telegram-bot-api-tmp-${GITHUB_RUN_ID:-local}"
SPLIT_DIR="${RUNNER_TEMP:-/tmp}/telegram-upload-parts-${GITHUB_RUN_ID:-local}"
UPLOAD_ERRORS=0

log() { printf '[telegram-upload] %s\n' "$*"; }

require_env() {
  local key
  for key in TELEGRAM_BOT_TOKEN TELEGRAM_CHAT_ID TELEGRAM_API_ID TELEGRAM_API_HASH BOT_API_BIN; do
    if [[ -z "${!key:-}" ]]; then
      log "Missing $key; Telegram upload skipped."
      exit 0
    fi
  done
}

cleanup() {
  local response=""
  if [[ "$API_READY" == "1" ]]; then
    log "Releasing the same bot token from this temporary Local Bot API instance..."
    # Telegram documents logOut for moving a bot from one local API server to another.
    response="$(curl --silent --show-error --max-time 45 -X POST \
      "$API_BASE/bot${TELEGRAM_BOT_TOKEN}/logOut" 2>/dev/null || true)"
    if jq -e '.ok == true and .result == true' >/dev/null 2>&1 <<<"$response"; then
      log "Bot session released successfully."
    else
      log "WARNING: Local Bot API logOut was not confirmed. Response: ${response:-no response}"
      log "If a later run says the bot is logged in elsewhere, release it from that previous API instance first."
    fi
  fi
  if [[ -n "$API_PID" ]] && kill -0 "$API_PID" 2>/dev/null; then
    kill "$API_PID" 2>/dev/null || true
    wait "$API_PID" 2>/dev/null || true
  fi
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

# Secrets pasted into GitHub often carry a trailing newline/space, which silently breaks
# the Bot API URL (curl fails, the script saw "no response"). Strip all whitespace.
for _k in TELEGRAM_BOT_TOKEN TELEGRAM_CHAT_ID TELEGRAM_API_ID TELEGRAM_API_HASH; do
  _v="${!_k:-}"
  if [[ -n "$_v" && "$_v" != "$(printf '%s' "$_v" | tr -d '[:space:]')" ]]; then
    log "NOTE: $_k contained whitespace/newline; stripped it. Re-save the secret without it."
  fi
  printf -v "$_k" '%s' "$(printf '%s' "$_v" | tr -d '[:space:]')"
done
unset _k _v
require_env
if [[ -f "$BOT_API_BIN" ]]; then chmod +x "$BOT_API_BIN" 2>/dev/null || true; fi
if [[ ! -x "$BOT_API_BIN" ]]; then
  log "Local Bot API executable missing or not executable: $BOT_API_BIN"
  log "Check BOT_REPO_READ_TOKEN and the telegram-bot-api file in kitsuneee02_bot."
  exit 1
fi

mkdir -p "$API_DATA" "$API_TMP" "$SPLIT_DIR"
log "Starting a temporary Local Bot API on this GitHub runner..."
"$BOT_API_BIN" \
  --local \
  --api-id="$TELEGRAM_API_ID" \
  --api-hash="$TELEGRAM_API_HASH" \
  --http-port=8081 \
  --http-ip-address=127.0.0.1 \
  --dir="$API_DATA" \
  --temp-dir="$API_TMP" \
  --verbosity="${BOT_API_VERBOSITY:-1}" \
  >"${RUNNER_TEMP:-/tmp}/telegram-bot-api.log" 2>&1 &
API_PID=$!

ME=""
for _ in $(seq 1 60); do
  if ! kill -0 "$API_PID" 2>/dev/null; then
    log "Local Bot API exited during startup. Log follows:"
    cat "${RUNNER_TEMP:-/tmp}/telegram-bot-api.log" || true
    exit 1
  fi
  ME="$(curl --silent --show-error --max-time 5 "$API_BASE/bot${TELEGRAM_BOT_TOKEN}/getMe" 2>/dev/null || true)"
  if jq -e '.ok == true' >/dev/null 2>&1 <<<"$ME"; then
    API_READY=1
    break
  fi
  sleep 2
done
if [[ "$API_READY" != "1" ]]; then
  log "Could not authenticate the bot on the temporary Local Bot API."
  log "Response: ${ME:-no response}"
  log "--- diagnostics ---"
  log "server process alive: $(kill -0 "$API_PID" 2>/dev/null && echo yes || echo no)"
  (ss -ltnp 2>/dev/null | grep -E ':8081\b' || echo "nothing listening on :8081") | sed 's/^/[telegram-upload]   /'
  for dc in 149.154.167.51 149.154.175.53 149.154.167.91 91.108.56.130; do
    if timeout 5 bash -c "</dev/tcp/$dc/443" 2>/dev/null; then log "  tcp $dc:443 reachable"; else log "  tcp $dc:443 NOT reachable"; fi
  done
  log "  getMe from this server: $(curl -sS -m 5 "$API_BASE/bot${TELEGRAM_BOT_TOKEN}/getMe" 2>&1 | head -c 300)"
  log "  cloud api.telegram.org getMe: $(curl -sS -m 10 "https://api.telegram.org/bot${TELEGRAM_BOT_TOKEN}/getMe" 2>&1 | head -c 300)"
  log "--- end diagnostics ---"
  log "If this bot has never been moved to Local Bot API, run kitsuneee02_bot/scripts/logout-hosted.py once before the first CI upload."
  log "If it was previously authenticated on a different Local Bot API server, call logOut on that old local endpoint before switching."
  cat "${RUNNER_TEMP:-/tmp}/telegram-bot-api.log" || true
  exit 1
fi
BOT_USERNAME="$(jq -r '.result.username // "unknown"' <<<"$ME")"
log "Authenticated as @${BOT_USERNAME}; target chat ${TELEGRAM_CHAT_ID}."

RUN_URL="https://github.com/${GITHUB_REPOSITORY}/actions/runs/${GITHUB_RUN_ID}"
if [[ "${TELEGRAM_TEST_ONLY:-0}" == "1" ]]; then
  resp="$(curl -sS -m 60 --form-string "chat_id=${TELEGRAM_CHAT_ID}" \
    --form-string "text=✅ ${ROM_NAME} CI bot test OK (${RUN_URL})" \
    "$API_BASE/bot${TELEGRAM_BOT_TOKEN}/sendMessage" 2>&1)" || true
  if jq -e '.ok == true' >/dev/null 2>&1 <<<"$resp"; then log "Test message sent."; exit 0; fi
  log "Test message failed: $resp"; exit 1
fi
RUN_STARTED_AT=""
if [[ -n "${GH_TOKEN:-}" ]]; then
  RUN_STARTED_AT="$(gh api "repos/${GITHUB_REPOSITORY}/actions/runs/${GITHUB_RUN_ID}" --jq '.run_started_at // .created_at' 2>/dev/null || true)"
fi
NOW_EPOCH="$(date -u +%s)"
FINISHED_TEXT="$(date -u '+%Y-%m-%d %H:%M:%S UTC')"
if [[ -n "$RUN_STARTED_AT" ]]; then
  START_EPOCH="$(date -u -d "$RUN_STARTED_AT" +%s 2>/dev/null || echo "$NOW_EPOCH")"
  STARTED_TEXT="$(date -u -d "$RUN_STARTED_AT" '+%Y-%m-%d %H:%M:%S UTC' 2>/dev/null || echo "$RUN_STARTED_AT")"
else
  START_EPOCH="$NOW_EPOCH"
  STARTED_TEXT="Unavailable"
fi
ELAPSED=$(( NOW_EPOCH - START_EPOCH ))
(( ELAPSED < 0 )) && ELAPSED=0
HOURS=$(( ELAPSED / 3600 )); MINUTES=$(( (ELAPSED % 3600) / 60 )); SECS=$(( ELAPSED % 60 ))
RUNTIME_TEXT="${HOURS}h ${MINUTES}m ${SECS}s"
# Resumed builds: add the time the earlier runs already spent (see runtime-chain.sh).
TOTAL_LINE=""
PREV_TOTAL="$(bash "$(dirname "${BASH_SOURCE[0]}")/runtime-chain.sh" read 2>/dev/null | tail -1)"
if [[ "$PREV_TOTAL" =~ ^[0-9]+$ ]] && (( PREV_TOTAL > 0 )); then
  ALL=$(( PREV_TOTAL + ELAPSED ))
  TOTAL_LINE=$'\n'"Total (all runs): $(( ALL / 3600 ))h $(( (ALL % 3600) / 60 ))m $(( ALL % 60 ))s"
fi

STAGE_HISTORY=""
STAGE_NUM="${STAGE:-1}"
for ((i=1; i<=STAGE_NUM; i++)); do
  if (( i == STAGE_NUM )); then
    PART="Stage ${i}: ROM generated"
  else
    PART="Stage ${i}: completed"
  fi
  [[ -n "$STAGE_HISTORY" ]] && STAGE_HISTORY+=$'\n'
  STAGE_HISTORY+="$PART"
done
RESUME_TEXT=""
if [[ -n "${RESUME_RUN_ID:-}" ]]; then
  RESUME_TEXT=$'\nResumed from run: '"${RESUME_RUN_ID}"' (stage '"${RESUME_FROM_STAGE:-1}"')'
fi

CAPTION="✅ ${ROM_NAME} Android ${ROM_ANDROID:-} ${BUILD_FLAVOR:-vanilla} build completed
${STAGE_HISTORY}
Started: ${STARTED_TEXT}
Finished: ${FINISHED_TEXT}
Runtime: ${RUNTIME_TEXT}${TOTAL_LINE}
Workflow: ${RUN_URL}${RESUME_TEXT}"

send_document() {
  local file="$1" caption="$2" response
  response="$(curl --silent --show-error --max-time 14400 \
    -F "chat_id=${TELEGRAM_CHAT_ID}" \
    -F "document=@${file};filename=$(basename "$file")" \
    --form-string "caption=${caption}" \
    "$API_BASE/bot${TELEGRAM_BOT_TOKEN}/sendDocument" 2>&1)" || {
      log "Upload request failed for $(basename "$file"): $response"
      return 1
    }
  if ! jq -e '.ok == true' >/dev/null 2>&1 <<<"$response"; then
    log "Telegram rejected $(basename "$file"): $response"
    return 1
  fi
  log "Uploaded $(basename "$file") ($(stat -c '%s' "$file") bytes)."
  return 0
}

send_text() {
  curl --silent --show-error --max-time 60 \
    -F "chat_id=${TELEGRAM_CHAT_ID}" --form-string "text=$1" \
    "$API_BASE/bot${TELEGRAM_BOT_TOKEN}/sendMessage" >/dev/null 2>&1 || log "Could not send the text notice."
}

upload_with_parts() {
  local file="$1" caption="$2" size base prefix part_count part_idx part part_caption
  local -a parts=()
  size="$(stat -c '%s' "$file")"
  if (( size <= MAX_PART_BYTES )); then
    send_document "$file" "$caption"
    return $?
  fi
  # Over Telegram's file limit: do not upload split parts (unusable to flash). Tell where the file is instead.
  if [[ "${TELEGRAM_SPLIT_LARGE:-0}" != 1 ]]; then
    log "$(basename "$file") is $(numfmt --to=iec "$size"), over the Telegram limit; not uploading it."
    send_text "⚠️ $(basename "$file") is $(numfmt --to=iec "$size"), over Telegram's file limit, so it was NOT uploaded.
$( [[ -s "$ROM_ROOT/sf_url" ]] && echo "Download (SourceForge): $(cat "$ROM_ROOT/sf_url")" )
Workflow run (Artifacts > ROM-blossom-${BUILD_FLAVOR:-gms}, kept 30 days):
${RUN_URL}"
    return 0
  fi
  base="$(basename "$file")"
  prefix="$SPLIT_DIR/${base}.part-"
  rm -f "${prefix}"* 2>/dev/null || true
  log "$(basename "$file") exceeds the safe single-file size; splitting into parts."
  split -b "$MAX_PART_BYTES" -d -a 3 "$file" "$prefix"
  mapfile -t parts < <(find "$SPLIT_DIR" -maxdepth 1 -type f -name "${base}.part-*" | sort)
  part_count="${#parts[@]}"
  part_idx=0
  for part in "${parts[@]}"; do
    part_idx=$((part_idx + 1))
    if (( part_idx == 1 )); then
      part_caption="${caption}"$'\n'"Part ${part_idx}/${part_count}"
    else
      part_caption="${base} — Part ${part_idx}/${part_count}"
    fi
    if ! send_document "$part" "$part_caption"; then
      return 1
    fi
  done
  rm -f "${parts[@]}"
  return 0
}

make_and_send_error_zip() {
  # Keep the archive outside ROM_ROOT: a full Btrfs workspace must not prevent
  # us from packaging and sending the reason for the failure.
  local error_dir="${RUNNER_TEMP:-/tmp}/telegram-error-${GITHUB_RUN_ID:-local}"
  local error_zip="${RUNNER_TEMP:-/tmp}/error-stage-${STAGE:-unknown}.zip"
  local f rel found=0
  local -a candidates=(
    "$ROM_ROOT/src/out/error.log"
    "$ROM_ROOT/src/out/soong.log"
    "$ROM_ROOT/diagnostics/error.log"
    "$ROM_ROOT/diagnostics/soong.log"
    "$ROM_ROOT/diagnostics/mem.log"
    "$ROM_ROOT/diagnostics/trim-report.txt"
    "$ROM_ROOT/diagnostics/collect.log"
    "$ROM_ROOT/diagnostics/build.log"
    "${RUNNER_TEMP:-/tmp}/repo-sync-stage-${STAGE:-1}.log"
    "${RUNNER_TEMP:-/tmp}/sync-disk-report-stage-${STAGE:-1}.txt"
  )
  rm -rf "$error_dir" "$error_zip"
  mkdir -p "$error_dir"
  for f in "${candidates[@]}"; do
    if [[ -s "$f" ]]; then
      case "$f" in
        "$ROM_ROOT"/*) rel="${f#"$ROM_ROOT/"}" ;;
        *) rel="runner-diagnostics/$(basename "$f")" ;;
      esac
      mkdir -p "$error_dir/$(dirname "$rel")"
      cp -f "$f" "$error_dir/$rel"
      found=$((found + 1))
    fi
  done
  if (( found == 0 )); then
    log "No error logs were produced; nothing will be uploaded."
    return 0
  fi
  python3 - "$error_dir" "$error_zip" <<'PY'
import pathlib, sys, zipfile
source = pathlib.Path(sys.argv[1])
target = pathlib.Path(sys.argv[2])
with zipfile.ZipFile(target, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=6) as z:
    for path in sorted(source.rglob("*")):
        if path.is_file():
            z.write(path, path.relative_to(source))
PY
  local failure_history=""
  for ((i=1; i<=STAGE_NUM; i++)); do
    if (( i == STAGE_NUM )); then
      part="Stage ${i}: failed"
    else
      part="Stage ${i}: completed"
    fi
    [[ -n "$failure_history" ]] && failure_history+=$'\n'
    failure_history+="$part"
  done
  local failure_caption="❌ ${ROM_NAME} Android ${ROM_ANDROID:-} ${BUILD_FLAVOR:-vanilla} build failed
${failure_history}
Started: ${STARTED_TEXT}
Failed at: ${FINISHED_TEXT}
Runtime: ${RUNTIME_TEXT}${TOTAL_LINE}
Workflow: ${RUN_URL}"
  if ! upload_with_parts "$error_zip" "$failure_caption"; then
    UPLOAD_ERRORS=$((UPLOAD_ERRORS + 1))
  fi
  return 0
}

if [[ "$MODE" == "failure" ]]; then
  make_and_send_error_zip
  exit "$UPLOAD_ERRORS"
fi

shopt -s nullglob
rom_zips=()
ota_zips=()
for file in "$RELEASE_DIR"/*.zip; do
  if [[ "$(basename "$file")" == *ota*.zip ]]; then ota_zips+=("$file"); else rom_zips+=("$file"); fi
done
# The OTA zip is normally a byte-identical copy of the ROM zip; send it only if it is all there is.
(( ${#rom_zips[@]} == 0 )) && rom_zips=("${ota_zips[@]}")

if (( ${#rom_zips[@]} == 0 )); then
  log "No ROM ZIP found in $RELEASE_DIR; trying to upload available error logs instead."
  make_and_send_error_zip
  exit "$UPLOAD_ERRORS"
fi

# The first file carries the build information in its caption; boot.img follows.
first=1
for file in "${rom_zips[@]}" "$RELEASE_DIR/boot.img"; do
  [[ -f "$file" ]] || continue
  if (( first )); then
    caption="$CAPTION"
    first=0
  else
    caption="$(basename "$file")"
  fi
  if ! upload_with_parts "$file" "$caption"; then
    UPLOAD_ERRORS=$((UPLOAD_ERRORS + 1))
  fi
done

if (( UPLOAD_ERRORS )); then
  log "Finished with ${UPLOAD_ERRORS} failed file upload(s). GitHub Release remains available: ${RUN_URL}"
  exit 1
fi
log "ROM and boot.img were sent to Telegram."
