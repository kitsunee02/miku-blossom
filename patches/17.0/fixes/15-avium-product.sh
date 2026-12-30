
#!/usr/bin/env bash
# scope: all
# Validate the Avium-specific blossom tree and connect CI signing keys.
set -euo pipefail

# Avium has no vendor/lineage (its common config is vendor/avium/config), but the Lineage-style device tree still
# inherits vendor/lineage/config/common_full_phone.mk ("does not exist" -> lunch falls back to aosp_arm64).
if [[ ! -d vendor/lineage && -d vendor/avium/config ]]; then
  { grep -l 'vendor/lineage/config/' device/xiaomi/blossom/*.mk 2>/dev/null || true; } | while read -r f; do
    sed -i 's#vendor/lineage/config/#vendor/avium/config/#g' "$f"
    echo "[fixups] $f: vendor/lineage/config -> vendor/avium/config"
  done
fi

python3 -I - <<'PY'
import re
from pathlib import Path

root = Path("device/xiaomi/blossom")
products = root / "AndroidProducts.mk"
product = root / "lineage_blossom.mk"
device = root / "device.mk"

for path in (products, product, device):
    if not path.is_file():
        raise SystemExit(
            f"::error::Required Avium blossom file is missing: {path}"
        )

product_text = product.read_text(encoding="utf-8")
products_text = products.read_text(encoding="utf-8")

# Verify the actual product rather than assuming it is Lineage-branded.
required = {
    "PRODUCT_NAME": "lineage_blossom",
    "PRODUCT_DEVICE": "blossom",
}

for key, expected in required.items():
    pattern = rf"^\s*{key}\s*:=\s*{re.escape(expected)}\s*$"
    if not re.search(pattern, product_text, re.MULTILINE):
        raise SystemExit(
            f"::error::{product} does not define {key} := {expected}"
        )

if "vendor/avium/" not in product_text:
    print("::warning::lineage_blossom.mk does not inherit anything from vendor/avium")

if "lineage_blossom.mk" not in products_text:
    raise SystemExit(
        f"::error::{products} does not register lineage_blossom.mk"
    )

print("[fixups] verified existing Avium blossom product")

# sign-keys.sh generates this file in ROM_KEYS_DIR.
# The device tree currently includes vendor/private/keys/keys.mk,
# but CI generates keys under vendor/lineage-priv/keys.
keys_include = "-include vendor/lineage-priv/keys/keys.mk"

if keys_include not in product_text:
    private_include = "-include vendor/private/keys/keys.mk"

    if private_include in product_text:
        product_text = product_text.replace(
            private_include,
            private_include + "\n" + keys_include,
            1
        )
    else:
        product_text = product_text.rstrip() + "\n\n" + keys_include + "\n"

    product.write_text(product_text, encoding="utf-8")
    print("[fixups] connected CI-generated signing keys")
else:
    print("[fixups] CI signing keys already connected")
PY

# Skip the debug boot image and test-harness ramdisk that userdebug builds add by default. Under Avium's partial
# analysis nothing produces test_harness_ramdisk/adb_debug.prop, and the flashable ROM does not use these images.
if ! grep -q '^PRODUCT_BUILD_DEBUG_BOOT_IMAGE' device/xiaomi/blossom/lineage_blossom.mk; then
  printf '\nPRODUCT_BUILD_DEBUG_BOOT_IMAGE := false\n' >> device/xiaomi/blossom/lineage_blossom.mk
  echo "[fixups] disabled the debug boot image"
fi
