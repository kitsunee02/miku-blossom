#!/usr/bin/env bash
# Shared build configuration. Override these through workflow inputs or env vars.
set -o allexport

export ROM_ROOT="${ROM_ROOT:-/home/runner/rom}"
export SRC="${SRC:-${ROM_ROOT}/src}"
export REPO_DIR="${REPO_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"

export ROM_VERSION="${ROM_VERSION:-15.0}"
export DEVICE="${DEVICE:-blossom}"

# ============================ EDIT FOR YOUR ROM ============================
# One ROM per branch: copy this template branch, then edit this block.
ROM_NAME="MyROM"                                   # shown in logs and release titles
ROM_MANIFEST_URL="https://github.com/example/manifest.git"
ROM_BRANCH="main"                                  # manifest branch or refs/tags/...
ROM_PRODUCT="myrom_blossom"                        # product name from the device tree
ROM_LUNCH_TARGET="myrom_blossom-bp1a-userdebug"    # exact lunch combo
ROM_BUILD_TARGET="bacon"                           # make target (bacon, hsin, blissify, ...)
ROM_RELEASE_PREFIX="myrom-android15-blossom"
ROM_BUILD_USERNAME="ci"
ROM_BUILD_HOSTNAME="blossom-ci"
# Path of the ROM's roomservice script, or "" when the local manifest lists everything.
ROM_ROOMSERVICE=""
ROM_VENDOR_DIR="vendor/myrom"                      # holds build/ and config/ (clang pruning)
# Extra exports as "KEY=value KEY2=value" (a caller's value wins), e.g. a build variant.
ROM_EXPORTS=""
# ===========================================================================

# Variable names keep the HSIN_ prefix for compatibility with the workflows.
export ROM_NAME ROM_RELEASE_PREFIX ROM_ROOMSERVICE ROM_VENDOR_DIR
export HSIN_MANIFEST_URL="${HSIN_MANIFEST_URL:-$ROM_MANIFEST_URL}"
export HSIN_BRANCH="${HSIN_BRANCH:-$ROM_BRANCH}"
export HSIN_PRODUCT="${HSIN_PRODUCT:-$ROM_PRODUCT}"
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
