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

# Bliss (voyager-qpr2) generates system_ext from PRODUCT_COPY_FILES through
# soong fsgen. It maps both lib/ and lib64/ copies to lib64, so libs shipped in
# both collide ("packaging conflict at lib64/..."). Make them multilib modules.
python3 -I - <<'PY'
import re
from pathlib import Path

d = Path("vendor/xiaomi/blossom")
bp, mk = d / "Android.bp", d / "blossom-vendor.mk"
for f in (bp, mk):
    if not f.is_file():
        raise SystemExit(f"::error::missing {f}")

libs = ["vendor.mediatek.hardware.dmc@1.1",
        "vendor.mediatek.hardware.dmc@1.2",
        "vendor.mediatek.hardware.mtkradioex@2.0"]

b = bp.read_text(encoding="utf-8")
m = mk.read_text(encoding="utf-8")
added = []
for lib in libs:
    name = lib + ".system_ext"
    if f'name: "{name}"' in b:
        continue
    b += f'''
cc_prebuilt_library_shared {{
\tname: "{name}",
\tstem: "{lib}",
\towner: "xiaomi",
\tstrip: {{ none: true, }},
\ttarget: {{
\t\tandroid_arm: {{ srcs: ["proprietary/system_ext/lib/{lib}.so"], }},
\t\tandroid_arm64: {{ srcs: ["proprietary/system_ext/lib64/{lib}.so"], }},
\t}},
\tcompile_multilib: "both",
\tcheck_elf_files: false,
\tprefer: true,
\tsystem_ext_specific: true,
}}
'''
    added.append(name)

pat = re.compile(r'^[^\n]*proprietary/system_ext/lib(?:64)?/(?:%s)\.so:[^\n]*\n' %
                 "|".join(re.escape(l) for l in libs), re.M)
m, n = pat.subn("", m)
if added:
    m = m.rstrip("\n") + "\n\nPRODUCT_PACKAGES += \\\n" + \
        " \\\n".join("    " + a for a in added) + "\n"
bp.write_text(b, encoding="utf-8")
mk.write_text(m, encoding="utf-8")
print(f"[fixups] system_ext multilib: added {len(added)} modules, removed {n} copy lines")
PY

# fsgen maps lib/ and lib64/ copy files to prebuilt_renderscript_bitcode
# (MultilibBoth), so both dirs install into lib64 and same-named files
# conflict (and pinning one arch breaks the image's primary-arch dependency).
# (incl. subdirs like lib/hw, lib64/egl). Install them with prebuilt_any at their exact path instead (arch-independent).
python3 -I - <<'PY'
from pathlib import Path

p = Path("build/soong/fsgen/prebuilt_etc_modules_gen.go")
if not p.is_file():
    raise SystemExit(f"::error::missing {p}")
s = p.read_text(encoding="utf-8")
if "fixups: lib dirs via prebuilt_any" in s:
    print("[fixups] fsgen lib/lib64 fix already applied")
    raise SystemExit(0)

anchor = "\trelDestDirFromInstallDirBase, _ := filepath.Rel(etcInstallPathKey, destDir)\n"
if s.count(anchor) != 1:
    raise SystemExit("::error::fsgen anchor not found; Bliss soong changed")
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
