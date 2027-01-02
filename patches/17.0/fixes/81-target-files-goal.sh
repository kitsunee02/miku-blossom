#!/usr/bin/env bash
# scope: all
# A goal for "target_files directory, no zip", used by split packaging (build-stage.sh).
# The name must end in "image" and have no / . : _ so that Soong's partial analysis treats it like `bacon`.
# A file path as a goal does not: it made the analysis fail (libmcs) or run out of memory (2027-01-02).
set -euo pipefail
d=vendor/avium/build/tasks
[[ -d "$d" ]] || { echo "::error::$d missing"; exit 1; }
printf '%s\n' '.PHONY: blossomtargetfilesimage' 'blossomtargetfilesimage: $(BUILT_TARGET_FILES_DIR)' > "$d/zz_blossom_target_files.mk"
echo "[fixups] added goal blossomtargetfilesimage"
