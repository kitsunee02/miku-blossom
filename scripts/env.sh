#!/usr/bin/env bash
# Shared build configuration. Override these through workflow inputs or env vars.
set -o allexport

export ROM_ROOT="${ROM_ROOT:-/home/runner/rom}"
export SRC="${SRC:-${ROM_ROOT}/src}"
export REPO_DIR="${REPO_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"

export ROM_VERSION="${ROM_VERSION:-15.0}"
export DEVICE="${DEVICE:-blossom}"

# ============================ EDIT FOR YOUR ROM ============================
# BlissOS (Voyager) branch: lunch + the `blissify` make target, vanilla variant.
ROM_NAME="BlissOS"                                   # shown in logs and release titles
ROM_MANIFEST_URL="https://github.com/BlissRoms/stable_releases"
ROM_BRANCH="voyager"                                  # manifest branch or refs/tags/...
ROM_PRODUCT="bliss_blossom"                        # product name from the device tree
ROM_LUNCH_TARGET="bliss_blossom-ap4a-userdebug"    # exact lunch combo
ROM_BUILD_TARGET="blissify"                           # make target (bacon, ...)
ROM_RELEASE_PREFIX="bliss-android15-blossom"
ROM_BUILD_USERNAME="fiyuu"
ROM_BUILD_HOSTNAME="fiyuu-blossom-ci"
# Path of the ROM's roomservice script, or "" when the local manifest lists everything.
ROM_ROOMSERVICE=""
ROM_VENDOR_DIR="vendor/bliss"                      # holds build/ and config/ (clang pruning)
# Release signing (optional). The signing keys are generated ONCE by the "Generate signing
# keys" workflow and kept as an encrypted archive in a PRIVATE repo, so every build signs with
# the same keys (that is what makes updates dirty-flashable).
#   ROM_KEYS_REPO     private repo holding gen_keys.py and, later, the encrypted archive
#   ROM_KEYS_DIR      where the ROM looks for keys.mk inside the source tree
#                     (e.g. vendor/private/keys, vendor/bliss-priv/keys)
#   ROM_KEYS_ARCHIVE  archive file name in that repo, e.g. bliss-keys.zip.gpg
# Needs the KEYS_TOKEN and KEYS_PASSPHRASE repository secrets.
# Enable after generating the keys once (see README) and adding KEYS_TOKEN + KEYS_PASSPHRASE:
#ROM_KEYS_REPO="kitsunee02/android_vendor_lineage-priv_keys"
#ROM_KEYS_DIR="vendor/private/keys"        # matches -include vendor/private/keys/keys.mk in the device tree
#ROM_KEYS_ARCHIVE="bliss-keys.zip.gpg"
ROM_KEYS_REPO=""
ROM_KEYS_DIR=""
ROM_KEYS_ARCHIVE=""
# Extra exports as "KEY=value KEY2=value" (a caller's value wins), e.g. a build variant.
ROM_EXPORTS="BLISS_BUILD_VARIANT=vanilla"
# ===========================================================================

export ROM_NAME ROM_RELEASE_PREFIX ROM_ROOMSERVICE ROM_VENDOR_DIR ROM_KEYS_REPO ROM_KEYS_DIR ROM_KEYS_ARCHIVE
export MANIFEST_URL="${MANIFEST_URL:-$ROM_MANIFEST_URL}"
export MANIFEST_BRANCH="${MANIFEST_BRANCH:-$ROM_BRANCH}"
export LUNCH_TARGET="${LUNCH_TARGET:-$ROM_LUNCH_TARGET}"
export BUILD_TARGET="${BUILD_TARGET:-$ROM_BUILD_TARGET}"
export VARIANT="${VARIANT:-userdebug}"
# Extra per-ROM exports, e.g. BLISS_BUILD_VARIANT=vanilla (a caller's value wins).
for kv in ${ROM_EXPORTS:-}; do
  k="${kv%%=*}"; v="${kv#*=}"
  [[ -n "${!k:-}" ]] || export "$k=$v"
done

export BUILD_USERNAME="${BUILD_USERNAME:-$ROM_BUILD_USERNAME}"
export BUILD_HOSTNAME="${BUILD_HOSTNAME:-$ROM_BUILD_HOSTNAME}"
export TZ=UTC
export LC_ALL=C.UTF-8
export USE_CCACHE=0
export SKIP_ABI_CHECKS=true
export PATH="${HOME}/bin:${PATH}"

set +o allexport
