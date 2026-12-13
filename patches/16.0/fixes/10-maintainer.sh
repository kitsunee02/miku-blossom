#!/usr/bin/env bash
# scope: all
# Maintainer string in Settings > About. Skipped when the string is not in this Bliss version.
set -euo pipefail
python3 -I - <<'PY'
import re
from pathlib import Path
p = Path("packages/apps/Settings/res/values/bliss_strings.xml")
if not p.is_file():
    print(f"[fixups] {p} not found, skipping"); raise SystemExit(0)
s = p.read_text(encoding="utf-8")
pat = re.compile(r'(<string\s+name="bliss_maintainer"[^>]*>)(.*?)(</string>)', re.DOTALL)
if not pat.search(s):
    print("[fixups] bliss_maintainer not found, skipping"); raise SystemExit(0)
p.write_text(pat.sub(lambda m: m.group(1) + "fiyuu | フィユウ" + m.group(3), s, count=1), encoding="utf-8")
print("[fixups] set bliss_maintainer")
PY
