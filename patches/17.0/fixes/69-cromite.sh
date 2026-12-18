#!/usr/bin/env bash
# scope: nogms
# BROWSER: build Cromite (kitsunee02/platform_packages_app_Cromite, a prebuilt APK kept in Git LFS, ~309 MiB) into the
# product partition. Its Android.bp overrides Jelly/Browser/Browser2, so the stock browser is replaced.
# Skipped for gms builds (WITH_GMS / gapps) and when BUILD_FLAVOR=gms: the GApps bring their own browser.
# If the download fails the build goes on without it (warning). Skip with SKIP_FIXES="69".
set -uo pipefail
SRC="${SRC:?SRC must be set}"
cd "$SRC"
if [[ "${BUILD_FLAVOR:-vanilla}" == "gms" ]]; then echo "[cromite] gms flavor: not adding Cromite"; exit 0; fi
URL="${CROMITE_URL:-https://github.com/kitsunee02/platform_packages_app_Cromite}"
REF="${CROMITE_REF:-main}"
P="packages/apps/Cromite"
DM="device/xiaomi/blossom/device.mk"
good() { [[ -f "$P/Cromite.apk" ]] && (( $(stat -c %s "$P/Cromite.apk") > 50000000 )); }

if ! good; then
  rm -rf "$P"
  if git lfs version >/dev/null 2>&1 \
     && git clone -q --depth 1 -b "$REF" "$URL" "$P"; then
    ( cd "$P" && git lfs install --local >/dev/null 2>&1; git lfs pull 2>&1 | tail -3 )
  fi
fi
if ! good; then
  echo "::warning::[cromite] could not fetch the real Cromite.apk (LFS); building without it"
  rm -rf "$P"; exit 0
fi
echo "[cromite] apk $(( $(stat -c %s "$P/Cromite.apk") / 1048576 )) MiB at $P"
rm -rf "$P/.git"

# install on the product partition (keeps system smaller)
if ! grep -q "product_specific" "$P/Android.bp"; then
  python3 -I - "$P/Android.bp" <<'PY'
import sys
p = sys.argv[1]; t = open(p).read()
t = t.replace('name: "Cromite",', 'name: "Cromite",\n    product_specific: true,', 1)
open(p, "w").write(t)
PY
fi
grep -q "ci: Cromite" "$DM" || printf '\n# ci: Cromite browser\nPRODUCT_PACKAGES += Cromite\n' >> "$DM"
echo "[cromite] PRODUCT_PACKAGES += Cromite"
exit 0
