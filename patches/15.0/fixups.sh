#!/usr/bin/env bash
set -euo pipefail
cd "${SRC:?SRC must be set to the source tree}"

python3 -I - <<'PY'
import re
from pathlib import Path

def update(path, tag, name, value):
    p = Path(path)
    if not p.is_file():
        raise SystemExit(f"::error::missing {path}")
    s = p.read_text(encoding="utf-8")
    pat = re.compile(rf'<{tag}(?=[\s>])([^>]*?)(?<!/)>(.*?)</{tag}>', re.DOTALL)
    hits = [m for m in pat.finditer(s)
            if (n := re.search(r'\bname\s*=\s*["\']([^"\']+)["\']', m.group(1)))
            and n.group(1) == name]
    if len(hits) != 1:
        raise SystemExit(f"::error::expected one <{tag}> {name} in {path}, found {len(hits)}")
    m = hits[0]
    p.write_text(s[:m.start(2)] + value + s[m.end(2):], encoding="utf-8")
    print(f"[fixups] set {name} in {path}")

update("packages/apps/Settings/res/values/bliss_strings.xml",
       "string", "bliss_maintainer", "fiyuu | フィユウ")
PY
