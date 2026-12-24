
#!/usr/bin/env bash
# scope: all
# Validate the Halcyon-specific blossom tree and connect CI signing keys.
set -euo pipefail

python3 -I - <<'PY'
import re
from pathlib import Path

root = Path("device/xiaomi/blossom")
products = root / "AndroidProducts.mk"
product = root / "halcyon_blossom.mk"
device = root / "device.mk"

for path in (products, product, device):
    if not path.is_file():
        raise SystemExit(
            f"::error::Required Halcyon blossom file is missing: {path}"
        )

product_text = product.read_text(encoding="utf-8")
products_text = products.read_text(encoding="utf-8")

# Verify the actual product rather than assuming it is Lineage-branded.
required = {
    "PRODUCT_NAME": "halcyon_blossom",
    "PRODUCT_DEVICE": "blossom",
}

for key, expected in required.items():
    pattern = rf"^\s*{key}\s*:=\s*{re.escape(expected)}\s*$"
    if not re.search(pattern, product_text, re.MULTILINE):
        raise SystemExit(
            f"::error::{product} does not define {key} := {expected}"
        )

if "vendor/halcyon/" not in product_text:
    print("::warning::halcyon_blossom.mk does not inherit anything from vendor/halcyon")

if "halcyon_blossom.mk" not in products_text:
    raise SystemExit(
        f"::error::{products} does not register halcyon_blossom.mk"
    )

print("[fixups] verified existing Halcyon blossom product")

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
