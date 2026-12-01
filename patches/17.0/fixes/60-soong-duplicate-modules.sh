
#!/usr/bin/env bash
# scope: all
# Remove duplicate MediaTek HIDL and protobuf vendorcompat modules.
set -euo pipefail

python3 -I - <<'PY'
import re
from pathlib import Path

def find_module_blocks(path, module_type, name):
    text = path.read_text(encoding="utf-8")

    pattern = re.compile(
        rf"(?ms)^{re.escape(module_type)}\s*\{{.*?^\}}\s*"
    )

    return [
        match for match in pattern.finditer(text)
        if re.search(
            rf'(?m)^\s*name:\s*"{re.escape(name)}"\s*,?\s*$',
            match.group(0)
        )
    ]

def require_one(path, module_type, name):
    if not path.is_file():
        raise SystemExit(f"::error::Missing {path}")

    matches = find_module_blocks(path, module_type, name)

    if len(matches) != 1:
        raise SystemExit(
            f"::error::Expected one {name} in {path}, found {len(matches)}"
        )

def remove_duplicate(path, module_type, name):
    if not path.is_file():
        raise SystemExit(f"::error::Missing {path}")

    text = path.read_text(encoding="utf-8")
    matches = find_module_blocks(path, module_type, name)

    if len(matches) == 0:
        print(f"[fixups] already removed: {name}")
        return

    if len(matches) != 1:
        raise SystemExit(
            f"::error::Expected one duplicate {name} in {path}, "
            f"found {len(matches)}"
        )

    match = matches[0]
    text = text[:match.start()] + text[match.end():]
    text = re.sub(r"\n{3,}", "\n\n", text)

    path.write_text(text, encoding="utf-8")
    print(f"[fixups] removed duplicate: {name}")

# 1. MediaTek: preserve the interfaces/ definitions.
mediatek_root = Path("hardware/mediatek/Android.bp")
mediatek_interfaces = Path("hardware/mediatek/interfaces/Android.bp")

mediatek_modules = [
    "hidl_vendor_mediatek_hardware_keymaster_attestation_interface",
    "hidl_vendor_mediatek_hardware_mms_interface",
]

for module in mediatek_modules:
    require_one(mediatek_interfaces, "prebuilt_hidl_interfaces", module)
    remove_duplicate(mediatek_root, "prebuilt_hidl_interfaces", module)

# 2. Protobuf: preserve the Lineage compatibility definitions.
lineage_compat = Path("hardware/lineage/compat/Android.bp")
aosp_prebuilt = Path("prebuilts/misc/protobuf_vendorcompat/Android.bp")

protobuf_modules = [
    "prebuilt_libprotobuf-cpp-full-21.12-vendorcompat",
    "prebuilt_libprotobuf-cpp-lite-21.12-vendorcompat",
]

for module in protobuf_modules:
    require_one(lineage_compat, "cc_prebuilt_library_shared", module)
    remove_duplicate(aosp_prebuilt, "cc_prebuilt_library_shared", module)

print("[fixups] all four Soong duplicate definitions handled")
PY
