#!/usr/bin/env bash
# Upload the finished ROM (zip, boot.img, SHA256SUMS) to GoFile, anonymous, no account or secret needed.
# All files go into one folder; the folder link is printed, written to $GITHUB_STEP_SUMMARY and to
# $ROM_ROOT/gofile-links.txt. A failed upload is a warning, never a build failure.
# GOFILE_DRY_RUN=1 only lists what would be uploaded. GOFILE_TOKEN (optional) uploads into your account.
set -uo pipefail

ROM_ROOT="${ROM_ROOT:-/home/runner/rom}"
REL="$ROM_ROOT/release"
warn() { echo "::warning::[gofile] $*"; }
log()  { echo "[gofile] $*"; }

[[ -d "$REL" ]] || { warn "no release directory; skipping."; exit 0; }
command -v jq >/dev/null 2>&1 || { warn "jq is missing; skipping."; exit 0; }

# Same file choice as sourceforge-upload.sh: byte-identical zips once, plus boot.img and SHA256SUMS.
declare -A chosen=()
FILES=()
for f in "$REL"/*.zip; do
  [[ -f "$f" ]] || continue
  h="$(sha256sum "$f" | cut -d' ' -f1)"
  cur="${chosen[$h]:-}"
  if [[ -z "$cur" ]] || { [[ "$cur" == *-ota.zip && "$f" != *-ota.zip ]]; }; then chosen[$h]="$f"; fi
done
for h in "${!chosen[@]}"; do FILES+=("${chosen[$h]}"); done
for f in "$REL"/boot.img "$REL"/SHA256SUMS; do [[ -f "$f" ]] && FILES+=("$f"); done
(( ${#FILES[@]} )) || { warn "nothing to upload."; exit 0; }
for f in "${FILES[@]}"; do log "  $(basename "$f") ($(stat -c %s "$f") bytes)"; done
[[ "${GOFILE_DRY_RUN:-0}" == 1 ]] && { log "dry run, nothing uploaded."; exit 0; }

AUTH=()
[[ -n "${GOFILE_TOKEN:-}" ]] && AUTH=(-H "Authorization: Bearer $GOFILE_TOKEN")
FOLDER=""; PAGE=""
upload() { # file -> prints JSON, returns 0 if status ok
  local f="$1" out hosts
  hosts=(upload.gofile.io)
  # Fallback list of upload servers, used if the generic host fails.
  out="$(curl -fsS -m 20 https://api.gofile.io/servers 2>/dev/null | jq -r '.data.servers[]?.name' 2>/dev/null | head -n 3)"
  for s in $out; do hosts+=("$s.gofile.io"); done
  local h
  for h in "${hosts[@]}"; do
    local extra=()
    [[ -n "$FOLDER" ]] && extra+=(-F "folderId=$FOLDER")
    resp="$(curl -sS --retry 2 --retry-delay 10 --connect-timeout 20 -m 5400 "${AUTH[@]}" "${extra[@]}" \
            -F "file=@$f" "https://$h/contents/uploadfile" 2>&1)" || { log "  $h: curl failed: $(tail -c 200 <<<"$resp")"; continue; }
    if [[ "$(jq -r '.status' <<<"$resp" 2>/dev/null)" == "ok" ]]; then return 0; fi
    log "  $h: $(head -c 200 <<<"$resp")"
  done
  return 1
}

LINKS="$ROM_ROOT/gofile-links.txt"; : > "$LINKS"
fail=0
for f in "${FILES[@]}"; do
  n="$(basename "$f")"
  log "uploading $n ..."
  ok=0
  for try in 1 2 3; do
    if upload "$f"; then ok=1; break; fi
    log "attempt $try failed for $n; waiting 30 s"; sleep 30
  done
  if (( ok )); then
    if [[ -z "$FOLDER" ]]; then
      FOLDER="$(jq -r '.data.parentFolder // empty' <<<"$resp")"
      TOKEN="$(jq -r '.data.guestToken // empty' <<<"$resp")"
      [[ -n "$TOKEN" && -z "${GOFILE_TOKEN:-}" ]] && AUTH=(-H "Authorization: Bearer $TOKEN")
    fi
    PAGE="$(jq -r '.data.downloadPage // empty' <<<"$resp")"
    log "done: $n -> $PAGE"
    echo "$n  $PAGE" >> "$LINKS"
  else
    warn "could not upload $n"; fail=1
  fi
done

if [[ -s "$LINKS" ]]; then
  echo "### GoFile" >> "${GITHUB_STEP_SUMMARY:-/dev/null}"
  sed 's/^/- /' "$LINKS" >> "${GITHUB_STEP_SUMMARY:-/dev/null}"
  log "links saved to $LINKS"
fi
exit 0
