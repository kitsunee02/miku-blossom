#!/usr/bin/env bash
# Generate the signing keys ONCE and write them as an encrypted archive. Mirrors the manual flow:
#   git clone <keys repo> $ROM_KEYS_DIR && cd there && venv + pip install && ./gen_keys.py
# then packs ~/.android-certs and $ROM_KEYS_DIR into $ROM_KEYS_ARCHIVE (gpg AES256).
set -euo pipefail
source "$(dirname "$0")/env.sh"
OUT="${1:?usage: gen-keys.sh <output dir>}"

for v in ROM_KEYS_REPO ROM_KEYS_DIR ROM_KEYS_ARCHIVE KEYS_TOKEN KEYS_PASSPHRASE; do
  [[ -n "${!v:-}" ]] || { echo "::error::$v is empty"; exit 1; }
done
echo "::add-mask::$KEYS_TOKEN"; echo "::add-mask::$KEYS_PASSPHRASE"

# Never overwrite existing keys: a different key makes older builds non-updatable.
if [[ -z "${FORCE_NEW_KEYS:-}" ]]; then
  W0="$(mktemp -d)"
  git clone -q --depth=1 "https://x-access-token:${KEYS_TOKEN}@github.com/${ROM_KEYS_REPO}.git" "$W0/r"
  if [[ -f "$W0/r/$ROM_KEYS_ARCHIVE" ]]; then
    echo "::error::$ROM_KEYS_ARCHIVE already exists in $ROM_KEYS_REPO. Re-run with force_new_keys=true only if you really want brand-new keys (every device must then be wiped)."
    exit 1
  fi
  rm -rf "$W0"
fi

pip3 install -q --break-system-packages pyOpenSSL cryptography 2>/dev/null || true
ROOT="$(mktemp -d)"; cd "$ROOT"
mkdir -p "$(dirname "$ROM_KEYS_DIR")"
git clone -q --depth=1 "https://x-access-token:${KEYS_TOKEN}@github.com/${ROM_KEYS_REPO}.git" "$ROM_KEYS_DIR"
rm -rf "$ROM_KEYS_DIR/.git"
rm -rf "$HOME/.android-certs"

( cd "$ROM_KEYS_DIR"
  python3 -m venv venv
  source venv/bin/activate
  pip install -q pyOpenSSL cryptography
  ./gen_keys.py
  deactivate
  rm -rf venv )

[[ -f "$ROM_KEYS_DIR/keys.mk" ]] || { echo "::error::gen_keys.py did not produce $ROM_KEYS_DIR/keys.mk"; exit 1; }

P="$(mktemp -d)"
mkdir -p "$P/keys"
cp -a "$HOME/.android-certs" "$P/android-certs"
cp -a "$ROM_KEYS_DIR/." "$P/keys/"
mkdir -p "$OUT"; rm -f "$OUT/$ROM_KEYS_ARCHIVE"
( cd "$P" && zip -qr keys.zip android-certs keys )
gpg --batch --yes --pinentry-mode loopback --symmetric --cipher-algo AES256 \
    --s2k-digest-algo SHA512 --s2k-count 65011712 --passphrase "$KEYS_PASSPHRASE" \
    -o "$OUT/$ROM_KEYS_ARCHIVE" "$P/keys.zip"
echo "[keys] wrote $OUT/$ROM_KEYS_ARCHIVE ($(find "$P/keys" -name '*.pk8' | wc -l) private keys)"
