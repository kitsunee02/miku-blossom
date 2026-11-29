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

# Fix Bliss environment initialization random hostname generator.
echo "[fixups] checking Bliss hostname generator"

BLISS_ENV="$SRC/vendor/bliss/build/envsetup.sh"

if [[ ! -f "$BLISS_ENV" ]]; then
    echo "::error::Missing $BLISS_ENV"
    exit 1
fi

python3 - "$BLISS_ENV" <<'PY'
from pathlib import Path
import sys

path = Path(sys.argv[1])
content = path.read_text(encoding="utf-8")

old = "ALPHA=$(cat /dev/urandom | tr -dc 'a-z0-9' | fold -w 4 | head -n 1)"
new = "ALPHA=$(openssl rand -hex 2)"

lines = content.splitlines(keepends=True)
old_matches = [i for i, line in enumerate(lines) if line.strip() == old]
new_matches = [i for i, line in enumerate(lines) if line.strip() == new]

if len(old_matches) == 1:
    i = old_matches[0]
    indent = lines[i][:len(lines[i]) - len(lines[i].lstrip())]
    newline = "\n" if lines[i].endswith("\n") else ""
    lines[i] = indent + new + newline
    path.write_text("".join(lines), encoding="utf-8")
    print("[fixups] Replaced random hostname generator")
elif len(old_matches) == 0 and len(new_matches) == 1:
    print("[fixups] Random hostname generator already fixed")
else:
    raise SystemExit(
        f"[fixups] Unexpected hostname generator state: "
        f"{len(old_matches)} old matches, {len(new_matches)} new matches"
    )
PY

bash -n "$BLISS_ENV"

echo "[fixups] Bliss hostname generator verified"
