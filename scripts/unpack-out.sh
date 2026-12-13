#!/usr/bin/env bash
# Restore the previous stage's out/ directory. Each tarball part is deleted as soon
# as it has been read, so the parts and the extracted tree never fill the disk together.
set -euo pipefail
source "$(dirname "$0")/env.sh"
mkdir -p "$SRC"
ls -lh "$ROM_ROOT/parts"
for part in "$ROM_ROOT/parts"/out.tar.zst.*; do
  cat "$part"
  rm -f "$part"
done | zstd -d -T0 -q | tar -C "$SRC" -m -xf -
rm -rf "$ROM_ROOT/parts"
touch "$SRC/out"/build-*.ninja "$SRC/out"/.kati_stamp-* "$SRC/out"/.siso_* 2>/dev/null || true
du -sh "$SRC/out"
df -h "$ROM_ROOT"
