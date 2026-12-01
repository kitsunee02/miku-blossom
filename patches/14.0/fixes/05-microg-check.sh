#!/usr/bin/env bash
# scope: all
# Bliss universe's microg variant inherits vendor/microg/products/gms.mk, but stable_releases
# universe does not sync vendor/microg. Fail early with a clear message instead of deep in Soong.
set -euo pipefail
[[ "${BLISS_BUILD_VARIANT:-}" == "microg" ]] || exit 0
if [[ ! -f vendor/microg/products/gms.mk ]]; then
  echo "::error::variant microg needs vendor/microg (not in the universe manifest). Add it to manifests/14.0/device.xml."
  exit 1
fi
echo "[fixups] vendor/microg present"
