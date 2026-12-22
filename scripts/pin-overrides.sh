#!/usr/bin/env bash
# TEMPORARY: rewrite the revision of chosen projects inside a pinned manifest before a
# resumed sync, so a fix pushed after the original run is picked up without redoing the
# earlier stages. Reads manifests/$ROM_VERSION/pin-overrides.txt, one "path sha" per line
# ('#' comments). Delete the file (and this script) once the build is done.
# Usage: pin-overrides.sh <pinned.xml>
set -euo pipefail
source "$(dirname "$0")/env.sh"
pinned="${1:?pinned manifest}"
list="$REPO_DIR/manifests/$ROM_VERSION/pin-overrides.txt"
[[ -f "$list" ]] || { echo "[pin-overrides] no override list, nothing to do"; exit 0; }
python3 -I - "$pinned" "$list" <<'PY'
import sys
import xml.etree.ElementTree as ET
pinned, lst = sys.argv[1], sys.argv[2]
want = {}
for line in open(lst, encoding="utf-8"):
    line = line.split("#", 1)[0].strip()
    if not line:
        continue
    path, sha = line.split()
    if len(sha) != 40 or any(c not in "0123456789abcdef" for c in sha):
        raise SystemExit(f"[pin-overrides] bad sha for {path}: {sha}")
    want[path] = sha
tree = ET.parse(pinned)
done = set()
for p in tree.getroot().iter("project"):
    path = p.get("path", p.get("name"))
    if path in want:
        print(f"[pin-overrides] {path}: {p.get('revision')} -> {want[path]}")
        p.set("revision", want[path])
        done.add(path)
missing = set(want) - done
if missing:
    raise SystemExit(f"[pin-overrides] project(s) not in the pinned manifest: {sorted(missing)}")
tree.write(pinned, encoding="UTF-8", xml_declaration=True)
PY
