#!/usr/bin/env bash
# scope: all
# fsgen maps lib/ and lib64/ copy files to prebuilt_renderscript_bitcode (MultilibBoth), so both
# dirs install into lib64 and same-named files conflict. Install them with prebuilt_any at their
# exact path instead (also covers lib/hw, lib64/egl, ...). Skipped if this soong has no such code.
set -euo pipefail
python3 -I - <<'PY'
from pathlib import Path

p = Path("build/soong/fsgen/prebuilt_etc_modules_gen.go")
if not p.is_file():
    print(f"[fixups] {p} not found, skipping"); raise SystemExit(0)
s = p.read_text(encoding="utf-8")
if "fixups: lib dirs via prebuilt_any" in s:
    print("[fixups] fsgen lib/lib64 fix already applied")
    raise SystemExit(0)

anchor = "\trelDestDirFromInstallDirBase, _ := filepath.Rel(etcInstallPathKey, destDir)\n"
if s.count(anchor) != 1:
    print("::warning::fsgen anchor not found (Bliss soong changed?), lib/lib64 fix NOT applied"); raise SystemExit(0)
s = s.replace(anchor, anchor + """\t// fixups: lib dirs via prebuilt_any
\tif etcInstallPathKey == "lib" || etcInstallPathKey == "lib64" {
\t\tetcInstallPathKey = ""
\t\tmoduleFactory = etc.PrebuiltAnyFactory
\t\trelDestDirFromInstallDirBase = destDir
\t}
""")
p.write_text(s, encoding="utf-8")
print("[fixups] fsgen lib/lib64 now installed via prebuilt_any")
PY
