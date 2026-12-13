#!/usr/bin/env bash
# scope: all
# Bliss envsetup builds a random hostname from /dev/urandom, which breaks under pipefail.
set -euo pipefail
f=vendor/bliss/build/envsetup.sh
[[ -f "$f" ]] || { echo "[fixups] $f not found, skipping"; exit 0; }
old="ALPHA=\$(cat /dev/urandom | tr -dc 'a-z0-9' | fold -w 4 | head -n 1)"
new="ALPHA=\$(openssl rand -hex 2)"
if grep -qF "$new" "$f"; then echo "[fixups] hostname generator already fixed"
elif grep -qF "$old" "$f"; then
  python3 -I - "$f" "$old" "$new" <<'PY'
import sys
from pathlib import Path
p, old, new = Path(sys.argv[1]), sys.argv[2], sys.argv[3]
p.write_text(p.read_text(encoding="utf-8").replace(old, new), encoding="utf-8")
PY
  bash -n "$f"; echo "[fixups] replaced random hostname generator"
else echo "[fixups] hostname generator line not found (upstream changed?), skipping"; fi
