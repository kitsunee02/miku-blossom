#!/usr/bin/env bash
# Resolve device dependencies before the first pinned manifest is generated.
# Only ROMs with a roomservice (ROM_ROOMSERVICE in roms/<rom>.env) need this; Hsin's
# roomservice expects the local device manifest to be named hsin.xml.
set -euo pipefail
source "$(dirname "$0")/env.sh"
cd "$SRC"

if [[ -z "${ROM_ROOMSERVICE:-}" ]]; then
  echo "[deps] $ROM_NAME: local manifest is complete, skipping roomservice"
  exit 0
fi

if [[ ! -f "$ROM_ROOMSERVICE" ]]; then
  echo "::error::$ROM_NAME roomservice not found at $ROM_ROOMSERVICE after repo sync"
  exit 1
fi

echo "[roomservice] resolving dependencies for $HSIN_PRODUCT (branch: $HSIN_BRANCH)"
ROOMSERVICE_DEFAULT_BRANCH="$HSIN_BRANCH" \
  python3 "$ROM_ROOMSERVICE" "$HSIN_PRODUCT" true
