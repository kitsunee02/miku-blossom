#!/usr/bin/env bash
# scope: all
# Template fix: kept soft so ROMs without build-manifest_xml.mk are unaffected.
set -euo pipefail
# build-manifest.xml runs `repo manifest -r`, which needs the git object stores that
# prune.sh deletes to save disk ("ResolveCommit" traceback at ~92% of the build).
# Use the pinned manifest that sync.sh already resolved instead (same content).
python3 -I - "$SRC" "${ROM_ROOT:-$(dirname "$SRC")}" <<'PY'
import sys, shutil
from pathlib import Path

src, rom_root = Path(sys.argv[1]), Path(sys.argv[2])
pinned = rom_root / "pinned.xml"
if not pinned.is_file():
    print(f"[fixups] {pinned} missing, skipping"); raise SystemExit(0)
shutil.copyfile(pinned, src / ".repo" / "build-manifest-pinned.xml")

old = "python3 .repo/repo/repo manifest -o - -r"
new = "cat .repo/build-manifest-pinned.xml"
files = [p for p in src.glob("vendor/*/build/tasks/build-manifest_xml.mk")]
if not files:
    print("[fixups] no build-manifest_xml.mk in this ROM, skipping"); raise SystemExit(0)
for f in files:
    t = f.read_text(encoding="utf-8")
    if new in t:
        print(f"[fixups] {f} already uses the pinned manifest")
    elif old in t:
        f.write_text(t.replace(old, new), encoding="utf-8")
        print(f"[fixups] {f}: build-manifest now uses the pinned manifest")
    else:
        print(f"::warning::unexpected build-manifest recipe in {f}, left unchanged")
PY
