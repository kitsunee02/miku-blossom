#!/usr/bin/env bash
# Shared build configuration. Override these through workflow inputs or env vars.
set -o allexport

export ROM_ROOT="${ROM_ROOT:-/home/runner/rom}"
export SRC="${SRC:-${ROM_ROOT}/src}"
export REPO_DIR="${REPO_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"

export ROM_VERSION="${ROM_VERSION:-15.0}"
export HSIN_MANIFEST_URL="${HSIN_MANIFEST_URL:-https://github.com/BlissRoms/stable_releases}"
export HSIN_BRANCH="${HSIN_BRANCH:-voyager}"
export DEVICE="${DEVICE:-blossom}"
export HSIN_PRODUCT="${HSIN_PRODUCT:-bliss_blossom}"
export LUNCH_TARGET="${LUNCH_TARGET:-bliss_blossom-ap4a-userdebug}"
export BUILD_TARGET="${BUILD_TARGET:-blissify}"
export BLISS_BUILD_VARIANT="${BLISS_BUILD_VARIANT:-vanilla}"

export BUILD_USERNAME="${BUILD_USERNAME:-fiyuu}"
export BUILD_HOSTNAME="${BUILD_HOSTNAME:-fiyuu-blossom-ci}"
export TZ=UTC
export LC_ALL=C.UTF-8
export USE_CCACHE=0
export SKIP_ABI_CHECKS=true
export PATH="${HOME}/bin:${PATH}"

set +o allexport
