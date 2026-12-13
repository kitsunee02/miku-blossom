
#!/usr/bin/env bash
# scope: all
# Fix duplicate MediaTek HIDL and protobuf vendorcompat modules.
set -euo pipefail

python3 -I - <<'PY'
import re
from pathlib import Path

def module_blocks(text, module_type, name):
    pattern = re.compile(
        rf"(?ms)^[ \t]*{re.escape(module_type)}[ \t]*"
        rf"\{{.*?^\}}[ \t]*(?:\n|$)"
    )
    name_pattern = re.compile(
        rf'(?m)^[ \t]*name:[ \t]*"{re.escape(name)}"[ \t]*,?[ \t]*$'
    )
    return [
        match for match in pattern.finditer(text)
        if name_pattern.search(match.group())
    ]

def require_one(path, module_type, name):
    if not path.is_file():
        raise SystemExit(f"::error::Missing {path}")

    matches = module_blocks(
        path.read_text(encoding="utf-8"), module_type, name
    )
    if len(matches) != 1:
        raise SystemExit(
            f"::error::Expected exactly one {name} in {path}; "
            f"found {len(matches)}"
        )

def remove_duplicate(path, module_type, name):
    if not path.is_file():
        raise SystemExit(f"::error::Missing {path}")

    text = path.read_text(encoding="utf-8")
    matches = module_blocks(text, module_type, name)

    if len(matches) == 0:
        print(f"[fixups] already removed: {name}")
        return

    if len(matches) != 1:
        raise SystemExit(
            f"::error::Expected one duplicate {name} in {path}; "
            f"found {len(matches)}"
        )

    match = matches[0]
    text = text[:match.start()] + text[match.end():]
    path.write_text(text, encoding="utf-8")
    print(f"[fixups] removed duplicate: {name}")

# 1. MediaTek:
# Keep interfaces/Android.bp; remove duplicates from hardware/mediatek/.
mediatek_root = Path("hardware/mediatek/Android.bp")
mediatek_interfaces = Path("hardware/mediatek/interfaces/Android.bp")

mediatek_modules = [
    "hidl_vendor_mediatek_hardware_keymaster_attestation_interface",
    "hidl_vendor_mediatek_hardware_mms_interface",
]

for name in mediatek_modules:
    require_one(mediatek_interfaces, "prebuilt_hidl_interfaces", name)
    remove_duplicate(mediatek_root, "prebuilt_hidl_interfaces", name)

# 2. Protobuf:
# Keep hardware/lineage/compat, which has the appropriate
# arm32/arm64 and 16 KB arm64-compatible definitions.
# Remove only the duplicate AOSP definitions.
lineage_bp = Path("hardware/lineage/compat/Android.bp")
aosp_bp = Path("prebuilts/misc/protobuf_vendorcompat/Android.bp")

protobuf_modules = [
    "libprotobuf-cpp-full-21.12-vendorcompat",
    "libprotobuf-cpp-lite-21.12-vendorcompat",
]

for name in protobuf_modules:
    require_one(lineage_bp, "cc_prebuilt_library_shared", name)
    remove_duplicate(aosp_bp, "cc_prebuilt_library_shared", name)

    remaining = module_blocks(
        aosp_bp.read_text(encoding="utf-8"),
        "cc_prebuilt_library_shared",
        name
    )
    if remaining:
        raise SystemExit(
            f"::error::AOSP duplicate remains: {name}"
        )

print("[fixups] all four duplicate Soong definitions handled")
PY
