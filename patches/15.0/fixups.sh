#!/usr/bin/env bash
# TEMPLATE: ROM-specific source-tree fixups. Runs after repo sync, before prune.
# Keep every fix here small and record it in the ROM's fix ledger so it can later
# move to the proper repo. Never use ALLOW_MISSING_DEPENDENCIES.
set -euo pipefail
cd "${SRC:?SRC must be set to the source tree}"

echo "[fixups] no fixups defined for this ROM yet"
