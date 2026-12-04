#!/usr/bin/env bash
# scope: all
# LineageOS Telephony uses TelephonyPermissions.isShell(), which is absent from
# PixelOS's Android 14 frameworks/base fork. Backport the upstream helper semantics.
set -euo pipefail

FILE="${SRC:?SRC must be set}/frameworks/base/telephony/common/com/android/internal/telephony/TelephonyPermissions.java"
if [[ ! -f "$FILE" ]]; then
    echo "::error::TelephonyPermissions.java not found: $FILE" >&2
    exit 1
fi

python3 - "$FILE" <<'PY'
import sys
from pathlib import Path

path = Path(sys.argv[1])
source = path.read_text(encoding="utf-8")

if "public static boolean isShell(int uid)" in source:
    print("[fixups] TelephonyPermissions.isShell() already exists")
    raise SystemExit(0)

for required in ("import android.os.Process;", "import android.os.UserHandle;"):
    if required not in source:
        raise SystemExit(f"::error::Required import missing from TelephonyPermissions.java: {required}")

anchor = "    private TelephonyPermissions() {}"
if source.count(anchor) != 1:
    raise SystemExit("::error::Expected TelephonyPermissions constructor not found uniquely; source left unchanged")

method = """

    /**
     * @return true if the specified {@code uid} is for a SHELL process, no matter if runs
     * as system user or not.
     */
    public static boolean isShell(int uid) {
        return UserHandle.isSameApp(uid, Process.SHELL_UID);
    }"""

source = source.replace(anchor, anchor + method, 1)
path.write_text(source, encoding="utf-8")
print("[fixups] backported TelephonyPermissions.isShell()")
PY
