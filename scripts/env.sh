#!/usr/bin/env bash
# Shared build configuration. Override these through workflow inputs or env vars.
set -o allexport

export ROM_ROOT="${ROM_ROOT:-/home/runner/rom}"
export SRC="${SRC:-${ROM_ROOT}/src}"
export REPO_DIR="${REPO_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"

export ROM_VERSION="${ROM_VERSION:-15.0}"
export DEVICE="${DEVICE:-blossom}"

# Select the ROM profile (roms/<rom>.env). Workflow inputs / env vars still override it.
export ROM="${ROM:-hsin}"
if [[ ! -f "$REPO_DIR/roms/$ROM.env" ]]; then
  echo "::error::unknown ROM '$ROM' (no roms/$ROM.env)" >&2
  return 1 2>/dev/null || exit 1
fi
source "$REPO_DIR/roms/$ROM.env"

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
