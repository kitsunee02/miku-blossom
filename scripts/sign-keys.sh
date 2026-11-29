#!/usr/bin/env bash
# Release signing keys, using the maintainer's own key repo and gen_keys.py.
#   generate        clone $ROM_KEYS_REPO into $ROM_KEYS_DIR, venv + pip, ./gen_keys.py
#   pack <file>     zip ~/.android-certs + $ROM_KEYS_DIR, encrypt (gpg AES256, KEYS_PASSPHRASE)
#   restore <file>  decrypt and put both folders back, so the same keys are reused
# Run from anywhere after `repo sync`; everything happens relative to $SRC.
set -euo pipefail
source "$(dirname "$0")/env.sh"
cmd="${1:?usage: sign-keys.sh generate|pack|restore [file]}"
cd "$SRC"

pass() {
  [[ -n "${KEYS_PASSPHRASE:-}" ]] || { echo "::error::repository secret KEYS_PASSPHRASE is empty"; exit 1; }
  echo "::add-mask::$KEYS_PASSPHRASE"
}

case "$cmd" in
  generate)
    rm -rf "$ROM_KEYS_DIR"
    mkdir -p "$(dirname "$ROM_KEYS_DIR")"
    git clone --depth=1 "$ROM_KEYS_REPO" "$ROM_KEYS_DIR"
    cd "$ROM_KEYS_DIR"
    python3 -m venv venv
    # shellcheck disable=SC1091
    source venv/bin/activate
    pip install -q pyOpenSSL cryptography
    ./gen_keys.py
    deactivate
    cd - >/dev/null
    [[ -f "$ROM_KEYS_DIR/keys.mk" ]] || { echo "::error::gen_keys.py did not create $ROM_KEYS_DIR/keys.mk"; exit 1; }
    echo "[sign] generated keys: $(ls "$HOME/.android-certs" | wc -l) files in ~/.android-certs"
    ;;
  pack)
    out="${2:?pack needs an output file}"; pass
    P="$(mktemp -d)"; trap 'rm -rf "$P"' EXIT
    mkdir -p "$P/keys"
    cp -a "$HOME/.android-certs" "$P/android-certs"
    ( cd "$ROM_KEYS_DIR" && tar --exclude=./.git --exclude=./venv -cf - . ) | tar -xf - -C "$P/keys"
    ( cd "$P" && zip -qr keys.zip android-certs keys )
    mkdir -p "$(dirname "$out")"; rm -f "$out"
    gpg --batch --yes --quiet --pinentry-mode loopback --symmetric --cipher-algo AES256 \
        --s2k-digest-algo SHA512 --s2k-count 65011712 --passphrase "$KEYS_PASSPHRASE" \
        -o "$out" "$P/keys.zip"
    echo "[sign] packed encrypted keys -> $out"
    ;;
  restore)
    in="${2:?restore needs the encrypted file}"; pass
    P="$(mktemp -d)"; trap 'rm -rf "$P"' EXIT
    gpg --batch --yes --quiet --pinentry-mode loopback --passphrase "$KEYS_PASSPHRASE" -o "$P/keys.zip" -d "$in"
    unzip -q "$P/keys.zip" -d "$P/x"
    [[ -d "$P/x/android-certs" && -f "$P/x/keys/keys.mk" ]] || { echo "::error::bad keys archive layout"; exit 1; }
    rm -rf "$HOME/.android-certs" "$ROM_KEYS_DIR"
    mkdir -p "$HOME/.android-certs" "$ROM_KEYS_DIR"
    cp -a "$P/x/android-certs/." "$HOME/.android-certs/"
    cp -a "$P/x/keys/." "$ROM_KEYS_DIR/"
    echo "[sign] restored ~/.android-certs and $ROM_KEYS_DIR"
    ;;
  *) echo "unknown command $cmd" >&2; exit 2 ;;
esac
