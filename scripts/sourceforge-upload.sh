#!/usr/bin/env bash
# Upload the finished ROM to SourceForge (File Release System) as
#   /home/frs/project/$SF_PROJECT/$ROM_SF_DIR/<YYYYMMDD>/<files>
# e.g. https://sourceforge.net/projects/xiaomiblossom/files/bliss/20261203/
# Needs secrets SF_USER (SourceForge username) and SF_SSH_KEY (private key whose PUBLIC half is added at
# https://sourceforge.net/auth/shell_services). Without them this is skipped. A failed upload is a warning, never a build failure.
# SF_DRY_RUN=1 only prints what would happen.
set -uo pipefail

ROM_ROOT="${ROM_ROOT:-/home/runner/rom}"
SF_PROJECT="${SF_PROJECT:-xiaomiblossom}"
SF_HOST="frs.sourceforge.net"
DATE_DIR="${SF_DATE:-$(date -u +%Y%m%d)}"
REL="$ROM_ROOT/release"
warn() { echo "::warning::[sourceforge] $*"; }
log()  { echo "[sourceforge] $*"; }

[[ -n "${ROM_SF_DIR:-}" ]] || { warn "ROM_SF_DIR is not set for this branch; skipping."; exit 0; }
if [[ -z "${SF_USER:-}" || -z "${SF_SSH_KEY:-}" ]]; then
  [[ "${SF_DRY_RUN:-0}" == 1 ]] || { warn "secrets SF_USER / SF_SSH_KEY are missing; skipping SourceForge upload."; exit 0; }
fi
[[ -d "$REL" ]] || { warn "no release directory; skipping."; exit 0; }

# Pick files: ROM zip(s) and boot.img. Byte-identical zips (e.g. <product>-ota.zip) are uploaded once, under the name
# that does not end in "-ota.zip" when there is a choice.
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

BASE="/home/frs/project/${SF_PROJECT}/${ROM_SF_DIR}"
DEST="${BASE}/${DATE_DIR}"
URL="https://sourceforge.net/projects/${SF_PROJECT}/files/${ROM_SF_DIR}/${DATE_DIR}/"
log "target $SF_HOST:$DEST"
for f in "${FILES[@]}"; do log "  $(basename "$f") ($(stat -c %s "$f") bytes)"; done
if [[ "${SF_DRY_RUN:-0}" == 1 ]]; then log "dry run, nothing uploaded. URL would be $URL"; exit 0; fi

install -d -m 700 ~/.ssh
KEY="$HOME/.ssh/sf_ci_key"
printf '%s\n' "$SF_SSH_KEY" | tr -d '\r' > "$KEY"; chmod 600 "$KEY"
ssh-keyscan -T 15 -t ed25519,rsa,ecdsa "$SF_HOST" >> ~/.ssh/known_hosts 2>/dev/null || true
SSH_OPTS=(-i "$KEY" -o IdentitiesOnly=yes -o StrictHostKeyChecking=accept-new -o BatchMode=yes -o ServerAliveInterval=30 -o ServerAliveCountMax=10)

sftp_batch() { sftp "${SSH_OPTS[@]}" -b - "$SF_USER@$SF_HOST" 2>&1; }

# Create the ROM folder and the date folder; "-" makes sftp ignore "already exists".
out="$(printf -- '-mkdir %s\n-mkdir %s\n' "$BASE" "$DEST" | sftp_batch)" || { warn "could not log in or create folders: $(tail -n 3 <<<"$out" | tr '\n' ' ')"; rm -f "$KEY"; exit 0; }

# Skip files already there with the same size.
listing="$(printf 'ls -l %s\n' "$DEST" | sftp_batch || true)"
fail=0
for f in "${FILES[@]}"; do
  name="$(basename "$f")"; size="$(stat -c %s "$f")"
  if grep -E " ${size} .* ${name}\$" <<<"$listing" >/dev/null 2>&1; then log "$name already on SourceForge with the same size; skipping."; continue; fi
  ok=0
  for try in 1 2 3; do
    if rsync -a --partial --inplace -e "ssh ${SSH_OPTS[*]}" "$f" "$SF_USER@$SF_HOST:$DEST/"; then ok=1; break; fi
    log "upload of $name failed (attempt $try); retrying"; sleep 20
  done
  if (( ok )); then log "uploaded $name"; else warn "could not upload $name"; fail=1; fi
done
rm -f "$KEY"
if (( fail == 0 )); then
  echo "$URL" > "$ROM_ROOT/sf_url"
  log "done: $URL"
  [[ -n "${GITHUB_STEP_SUMMARY:-}" ]] && echo "### SourceForge: $URL" >> "$GITHUB_STEP_SUMMARY"
fi
exit 0
