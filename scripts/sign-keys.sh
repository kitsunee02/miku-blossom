#!/usr/bin/env bash
# Release signing keys, using the maintainer's own key repo and gen_keys.py.
#   generate        clone $ROM_KEYS_REPO into $ROM_KEYS_DIR, venv + pip, ./gen_keys.py
#   pack <file>     zip ~/.android-certs + $ROM_KEYS_DIR, AES-256 password-protected .7z, file names hidden (KEYS_PASSPHRASE)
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
    if [[ "${ROM_KEYS_GEN:-gen_keys.py}" == keys.sh ]]; then
      # VoltageOS template (vendor_voltage-priv_keys): ./keys.sh writes Android.bp + all keys into this dir (openssl only)
      mkdir -p "$HOME/.android-certs"
      ./keys.sh
      cd - >/dev/null
    else
      python3 -m venv venv
      # shellcheck disable=SC1091
      source venv/bin/activate
      pip install -q pyOpenSSL cryptography
      ./gen_keys.py
      deactivate
      cd - >/dev/null
      rm -rf "$ROM_KEYS_DIR/venv"   # ~50 MB of pip packages, not needed after key generation
    fi
    [[ -f "$ROM_KEYS_DIR/keys.mk" ]] || { echo "::error::gen_keys.py did not create $ROM_KEYS_DIR/keys.mk"; exit 1; }
    echo "[sign] generated keys: $(ls "$HOME/.android-certs" 2>/dev/null | wc -l) files in ~/.android-certs"
    ;;
  pack)
    out="${2:?pack needs an output file}"; pass
    P="$(mktemp -d)"; trap 'rm -rf "$P"' EXIT
    mkdir -p "$P/keys"
    cp -a "$HOME/.android-certs" "$P/android-certs"
    ( cd "$ROM_KEYS_DIR" && tar --dereference --exclude=./.git --exclude=./venv -cf - . ) | tar -xf - -C "$P/keys"
    mkdir -p "$(dirname "$out")"; rm -f "$out"
    out_abs="$(cd "$(dirname "$out")" && pwd)/$(basename "$out")"
    ( cd "$P" && 7z a -t7z -mhe=on -mx=5 -p"$KEYS_PASSPHRASE" -bso0 -bsp0 "$out_abs" android-certs keys )
    echo "[sign] packed encrypted keys -> $out"
    ;;
  restore)
    in="${2:?restore needs the encrypted file}"; pass
    P="$(mktemp -d)"; trap 'rm -rf "$P"' EXIT
    7z x -p"$KEYS_PASSPHRASE" -o"$P/x" -y -bso0 -bsp0 "$in" >/dev/null || { echo "::error::could not open $in (wrong KEYS_PASSPHRASE?)"; exit 1; }
    [[ -d "$P/x/android-certs" && -f "$P/x/keys/keys.mk" ]] || { echo "::error::bad keys archive layout"; exit 1; }
    rm -rf "$HOME/.android-certs" "$ROM_KEYS_DIR"
    mkdir -p "$HOME/.android-certs" "$ROM_KEYS_DIR"
    cp -a "$P/x/android-certs/." "$HOME/.android-certs/"
    cp -a "$P/x/keys/." "$ROM_KEYS_DIR/"
    echo "[sign] restored ~/.android-certs and $ROM_KEYS_DIR"
    ;;
  *) echo "unknown command $cmd" >&2; exit 2 ;;
esac
