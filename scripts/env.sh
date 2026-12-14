#!/usr/bin/env bash
# Shared build configuration. Override these through workflow inputs or env vars.
set -o allexport

export ROM_ROOT="${ROM_ROOT:-/home/runner/rom}"
export SRC="${SRC:-${ROM_ROOT}/src}"
export REPO_DIR="${REPO_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"

export ROM_VERSION="${ROM_VERSION:-17.0}"
export DEVICE="${DEVICE:-blossom}"

# ============================ EDIT FOR YOUR ROM ============================
# BlissOS Android 17 (xylobium): lunch + the `blissify` make target. The vanilla/microg/gms
# differences (BLISS_BUILD_VARIANT, WITH_GMS, GApps settings, lunch) live in buildflags.txt.
ROM_NAME="BlissOS"                                   # shown in logs and release titles
ROM_MANIFEST_URL="https://github.com/BlissRoms/stable_releases"
ROM_BRANCH="xylobium"                                  # manifest branch or refs/tags/...
ROM_PRODUCT="bliss_blossom"                        # product name from the device tree
ROM_LUNCH_TARGET="bliss_blossom-cp2a-userdebug"    # exact lunch combo
ROM_BUILD_TARGET="blissify"                           # make target (bacon, ...)
ROM_RELEASE_PREFIX="bliss-android17-blossom"
ROM_ANDROID="17"                                      # shown in captions and release titles
ROM_BUILD_USERNAME="fiyuu"
ROM_BUILD_HOSTNAME="fiyuu-blossom-ci"
# Path of the ROM's roomservice script, or "" when the local manifest lists everything.
ROM_ROOMSERVICE=""
ROM_VENDOR_DIR="vendor/bliss"                      # holds build/ and config/ (clang pruning)
# Release signing: clone the maintainer's key repo into ROM_KEYS_DIR and run gen_keys.py (venv + pip)
# after repo sync. All stages share one key set (stage 1 makes it, later stages restore it).
# Needs the KEYS_PASSPHRASE repository secret. Empty ROM_KEYS_REPO = default test keys.
ROM_KEYS_REPO="https://github.com/kitsunee02/android_vendor_lineage-priv_keys"
ROM_KEYS_DIR="vendor/lineage-priv/keys"
# Extra exports as "KEY=value KEY2=value" (a caller's value wins), e.g. a build variant.
ROM_EXPORTS=""
# ===========================================================================

export ROM_NAME ROM_ANDROID ROM_RELEASE_PREFIX ROM_ROOMSERVICE ROM_VENDOR_DIR ROM_KEYS_REPO ROM_KEYS_DIR
# Build flavor: vanilla | microg | gms (workflow input). buildflags.txt maps it to the
# ROM's variables and may set LUNCH_TARGET / BUILD_TARGET (workflow inputs win).
# TEST BRANCH ONLY: every stage stops siso (gracefully) this many minutes after its compile starts, so a
# stop-and-resume test takes minutes of compile instead of a whole 6-hour stage. Cancel the run when done.
export TEST_COMPILE_MIN="${TEST_COMPILE_MIN:-20}"
export BUILD_FLAVOR="${BUILD_FLAVOR:-vanilla}"
source "${REPO_DIR}/scripts/buildflags.sh" || return 1
export MANIFEST_URL="${MANIFEST_URL:-$ROM_MANIFEST_URL}"
export MANIFEST_BRANCH="${MANIFEST_BRANCH:-$ROM_BRANCH}"
# The blossom BoardConfig forces a prebuilt kernel, so skip unrelated kernel-platform trees.
export SYNC_GROUPS="${SYNC_GROUPS:-default,-kernel-platform}"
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

ROM_SF_DIR="bliss"   # SourceForge folder: /home/frs/project/$SF_PROJECT/$ROM_SF_DIR/<YYYYMMDD>/
SF_PROJECT="xiaomiblossom"
export ROM_SF_DIR SF_PROJECT

set +o allexport
