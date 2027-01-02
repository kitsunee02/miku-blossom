
#!/usr/bin/env bash
# scope: all
# Validate the Bliss-specific blossom tree and connect CI signing keys.
set -euo pipefail

python3 -I - <<'PY'
import re
from pathlib import Path

root = Path("device/xiaomi/blossom")
products = root / "AndroidProducts.mk"
product = root / "bliss_blossom.mk"
device = root / "device.mk"

for path in (products, product, device):
    if not path.is_file():
        raise SystemExit(
            f"::error::Required Bliss blossom file is missing: {path}"
        )

product_text = product.read_text(encoding="utf-8")
products_text = products.read_text(encoding="utf-8")

# Verify the actual product rather than assuming it is Lineage-branded.
required = {
    "PRODUCT_NAME": "bliss_blossom",
    "PRODUCT_DEVICE": "blossom",
}

for key, expected in required.items():
    pattern = rf"^\s*{key}\s*:=\s*{re.escape(expected)}\s*$"
    if not re.search(pattern, product_text, re.MULTILINE):
        raise SystemExit(
            f"::error::{product} does not define {key} := {expected}"
        )

if "vendor/bliss/config/common_full_phone.mk" not in product_text:
    raise SystemExit(
        f"::error::{product} does not inherit Bliss common phone configuration"
    )

if "$(LOCAL_DIR)/bliss_blossom.mk" not in products_text:
    raise SystemExit(
        f"::error::{products} does not register bliss_blossom.mk"
    )

if "bliss_blossom-userdebug" not in products_text:
    raise SystemExit(
        f"::error::{products} does not register a Bliss userdebug lunch choice"
    )

print("[fixups] verified existing Bliss blossom product")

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

# The device tree hardcodes BLISS_BUILD_VARIANT := vanilla, which overrides the CI's gms choice and
# silently produces a zip without Google apps. Write the requested variant into the product file.
want="${BLISS_BUILD_VARIANT:-vanilla}"
f=device/xiaomi/blossom/bliss_blossom.mk
grep -qE '^BLISS_BUILD_VARIANT[[:space:]]*:?=' "$f" || { echo "::error::$f: BLISS_BUILD_VARIANT line not found"; exit 1; }
sed -i -E "s/^BLISS_BUILD_VARIANT[[:space:]]*:?=.*/BLISS_BUILD_VARIANT := ${want}/" "$f"
echo "[fixups] Bliss variant: $want"
if [[ "$want" == gapps && ! -f vendor/gapps/arm64/arm64-vendor.mk ]]; then
  echo "::error::gapps requested but vendor/gapps/arm64/arm64-vendor.mk is missing"
  exit 1
fi
