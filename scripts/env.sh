#!/usr/bin/env bash
# Shared build configuration. Override these through workflow inputs or env vars.
set -o allexport

export ROM_ROOT="${ROM_ROOT:-/home/runner/rom}"
export SRC="${SRC:-${ROM_ROOT}/src}"
export REPO_DIR="${REPO_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"

export ROM_VERSION="${ROM_VERSION:-17.0}"
export DEVICE="${DEVICE:-blossom}"

# ============================ EDIT FOR YOUR ROM ============================
# AviumUI Android 17.2 (AviumUI/android_manifests, branch avium-17.2; AOSP android17-qpr2 + LineageOS 24.0): lunch lineage_blossom-cp4a + the `bacon` make target. The vanilla/gms
# difference (WITH_GMS) lives in buildflags.txt.
ROM_NAME="AviumUI"                                   # shown in logs and release titles
ROM_MANIFEST_URL="https://github.com/AviumUI/android_manifests"
ROM_BRANCH="avium-17.2"                                  # manifest branch or refs/tags/...
ROM_PRODUCT="lineage_blossom"                     # product name from the device tree
ROM_LUNCH_TARGET="lineage_blossom-cp4a-userdebug"    # exact lunch combo
ROM_BUILD_TARGET="bacon"                             # make target (bacon, ...)
ROM_RELEASE_PREFIX="avium-android17-blossom"
ROM_ANDROID="17"                                      # shown in captions and release titles
ROM_BUILD_USERNAME="fiyuu"
ROM_BUILD_HOSTNAME="fiyuu-blossom-ci"
# Path of the ROM's roomservice script, or "" when the local manifest lists everything.
ROM_ROOMSERVICE=""
ROM_VENDOR_DIR="vendor/avium"                    # holds build/ and config/ (clang pruning)
# Release signing: clone the maintainer's key repo into ROM_KEYS_DIR and run gen_keys.py (venv + pip)
# after repo sync. All stages share one key set (stage 1 makes it, later stages restore it).
# Needs the KEYS_PASSPHRASE repository secret. Empty ROM_KEYS_REPO = default test keys.
ROM_KEYS_REPO="https://github.com/kitsunee02/android_vendor_lineage-priv_keys"
ROM_KEYS_DIR="vendor/lineage-priv/keys"
# Extra exports as "KEY=value KEY2=value" (a caller's value wins), e.g. a build variant.
ROM_EXPORTS=""
# 1 = the disk is too small to zip with the full source present: build target_files first, delete the
# unneeded source, then make the OTA zip (package-only.sh), all in the same stage.
ROM_SPLIT_PACKAGE=1
# ===========================================================================

export ROM_SPLIT_PACKAGE ROM_NAME ROM_ANDROID ROM_RELEASE_PREFIX ROM_ROOMSERVICE ROM_VENDOR_DIR ROM_KEYS_REPO ROM_KEYS_DIR
# Build flavor: vanilla | microg | gms (workflow input). buildflags.txt maps it to the
# ROM's variables and may set LUNCH_TARGET / BUILD_TARGET (workflow inputs win).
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

ROM_SF_DIR="avium"   # SourceForge folder: /home/frs/project/$SF_PROJECT/$ROM_SF_DIR/<YYYYMMDD>/
SF_PROJECT="xiaomiblossom"
export ROM_SF_DIR SF_PROJECT

set +o allexport
