#!/usr/bin/env bash
# Install the ROM's signing keys before lunch/build (opt-in via ROM_KEYS_REPO).
#   1. clone the private keys repo, take $ROM_KEYS_ARCHIVE (gpg-encrypted zip)
#   2. decrypt with KEYS_PASSPHRASE
#   3. restore ~/.android-certs and $SRC/$ROM_KEYS_DIR exactly as gen_keys.py left them
# The archive is created once by scripts/gen-keys.sh ("Generate signing keys" workflow).
set -euo pipefail
source "$(dirname "$0")/env.sh"

if [[ -z "${ROM_KEYS_REPO:-}" ]]; then
  echo "[sign] no ROM_KEYS_REPO set: building with the default (test) keys"
  exit 0
fi
for v in ROM_KEYS_DIR ROM_KEYS_ARCHIVE; do
  [[ -n "${!v:-}" ]] || { echo "::error::$v must be set in scripts/env.sh when ROM_KEYS_REPO is set"; exit 1; }
done
for v in KEYS_TOKEN KEYS_PASSPHRASE; do
  [[ -n "${!v:-}" ]] || { echo "::error::repository secret $v is empty (needed for signing; unset ROM_KEYS_REPO to build with test keys)"; exit 1; }
  echo "::add-mask::${!v}"
done

W="$(mktemp -d)"; trap 'rm -rf "$W"' EXIT
git clone -q --depth=1 "https://x-access-token:${KEYS_TOKEN}@github.com/${ROM_KEYS_REPO}.git" "$W/repo"
if [[ ! -f "$W/repo/$ROM_KEYS_ARCHIVE" ]]; then
  echo "::error::$ROM_KEYS_ARCHIVE not found in $ROM_KEYS_REPO. Run the 'Generate signing keys' workflow once, download its artifact and commit the file to that private repo."
  exit 1
fi
gpg --batch --yes --quiet --pinentry-mode loopback --passphrase "$KEYS_PASSPHRASE" \
    -o "$W/keys.zip" -d "$W/repo/$ROM_KEYS_ARCHIVE"
unzip -q "$W/keys.zip" -d "$W/x"
[[ -d "$W/x/android-certs" && -f "$W/x/keys/keys.mk" ]] || {
  echo "::error::archive layout wrong (need android-certs/ and keys/keys.mk)"; exit 1; }

mkdir -p "$HOME/.android-certs" "$SRC/$ROM_KEYS_DIR"
cp -a "$W/x/android-certs/." "$HOME/.android-certs/"
cp -a "$W/x/keys/." "$SRC/$ROM_KEYS_DIR/"
echo "[sign] restored ~/.android-certs and $ROM_KEYS_DIR ($(find "$SRC/$ROM_KEYS_DIR" -name '*.pk8' | wc -l) private keys)"
