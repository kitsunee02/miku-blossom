#!/usr/bin/env bash
# Install the ROM's release signing keys into the source tree before lunch/build.
# Opt-in: does nothing unless ROM_KEYS_REPO is set in scripts/env.sh.
#
# The keys must already be GENERATED and committed to a PRIVATE repo. CI is stateless,
# so running gen_keys.py on every run would create different keys each time (and
# different keys per stage). Generate once locally, commit, and CI only clones them.
set -euo pipefail
source "$(dirname "$0")/env.sh"

if [[ -z "${ROM_KEYS_REPO:-}" || -z "${ROM_KEYS_DIR:-}" ]]; then
  echo "[sign] no ROM_KEYS_REPO set: building with the default (test) keys"
  exit 0
fi
if [[ -z "${KEYS_TOKEN:-}" ]]; then
  echo "::error::ROM_KEYS_REPO is set but the KEYS_TOKEN secret is empty. Add a read-only token for $ROM_KEYS_REPO as the KEYS_TOKEN repository secret (or unset ROM_KEYS_REPO to build with test keys)."
  exit 1
fi
echo "::add-mask::$KEYS_TOKEN"

cd "$SRC"
rm -rf "$ROM_KEYS_DIR"
mkdir -p "$(dirname "$ROM_KEYS_DIR")"
git clone -q --depth=1 "https://x-access-token:${KEYS_TOKEN}@github.com/${ROM_KEYS_REPO}.git" "$ROM_KEYS_DIR"
# Drop git metadata so the token (stored as the remote URL) never stays on disk.
rm -rf "$ROM_KEYS_DIR/.git"

if [[ ! -f "$ROM_KEYS_DIR/keys.mk" ]]; then
  echo "::error::$ROM_KEYS_REPO has no keys.mk: the keys were never generated. Run gen_keys.py locally once and commit the result to that private repo."
  exit 1
fi
echo "[sign] keys installed at $ROM_KEYS_DIR ($(find "$ROM_KEYS_DIR" -name '*.pk8' | wc -l) private keys)"
