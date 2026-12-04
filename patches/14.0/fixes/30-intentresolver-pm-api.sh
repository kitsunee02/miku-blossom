#!/usr/bin/env bash
# scope: all
# PixelOS Android 14 PackageManager exposes resolveActivityAsUser(Intent, flags, userId).
# The LineageOS IntentResolver injector has a newer overload with a separate resolvedType.
# Android 14 derives the resolved MIME type from the Intent itself.
set -euo pipefail

FILE="${SRC:?SRC must be set}/packages/modules/IntentResolver/java/src/com/android/intentresolver/IntentForwarderActivity.java"
if [[ ! -f "$FILE" ]]; then
    echo "::error::IntentForwarderActivity.java not found: $FILE" >&2
    exit 1
fi

python3 - "$FILE" <<'PY'
import sys
from pathlib import Path

path = Path(sys.argv[1])
source = path.read_text(encoding="utf-8")
marker = "CI_PIXEL14_PM_RESOLVE_COMPAT"

if marker in source:
    print("[fixups] IntentResolver PackageManager compatibility already applied")
    raise SystemExit(0)

old = """        public CompletableFuture<ResolveInfo> resolveActivityAsUser(Intent intent,
                String resolvedType, int flags, int userId) {
            return CompletableFuture.supplyAsync(
                    () -> getPackageManager().resolveActivityAsUser(intent,
                            resolvedType, flags, userId));
        }"""

new = """        public CompletableFuture<ResolveInfo> resolveActivityAsUser(Intent intent,
                String resolvedType, int flags, int userId) {
            // CI_PIXEL14_PM_RESOLVE_COMPAT
            // Android 14 derives the resolved MIME type from the Intent.
            return CompletableFuture.supplyAsync(
                    () -> getPackageManager().resolveActivityAsUser(intent, flags, userId));
        }"""

if old not in source:
    raise SystemExit("::error::Expected IntentResolver resolveActivityAsUser overload not found; source left unchanged")

source = source.replace(old, new, 1)
path.write_text(source, encoding="utf-8")
print("[fixups] adapted IntentResolver to the Android 14 PackageManager API")
PY
