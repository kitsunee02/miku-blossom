#!/usr/bin/env bash
set -euo pipefail
cd "${SRC:?SRC must be set to the source tree}"

# build-manifest.xml runs `repo manifest -r`, which needs the git object stores that
# prune.sh deletes to save disk ("ResolveCommit" traceback at ~92% of the build).
# Use the pinned manifest that sync.sh already resolved instead (same content).
python3 -I - "$SRC" "${ROM_ROOT:-$(dirname "$SRC")}" <<'PY'
import sys, shutil
from pathlib import Path

src, rom_root = Path(sys.argv[1]), Path(sys.argv[2])
pinned = rom_root / "pinned.xml"
if not pinned.is_file():
    raise SystemExit(f"::error::missing {pinned}")
shutil.copyfile(pinned, src / ".repo" / "build-manifest-pinned.xml")

old = "python3 .repo/repo/repo manifest -o - -r"
new = "cat .repo/build-manifest-pinned.xml"
files = [p for p in src.glob("vendor/*/build/tasks/build-manifest_xml.mk")]
if not files:
    raise SystemExit("::error::build-manifest_xml.mk not found under vendor/*/build/tasks")
for f in files:
    t = f.read_text(encoding="utf-8")
    if new in t:
        print(f"[fixups] {f} already uses the pinned manifest")
    elif old in t:
        f.write_text(t.replace(old, new), encoding="utf-8")
        print(f"[fixups] {f}: build-manifest now uses the pinned manifest")
    else:
        raise SystemExit(f"::error::unexpected build-manifest recipe in {f}")
PY
