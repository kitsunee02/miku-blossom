#!/usr/bin/env bash
# scope: all
# Preserve explicitly configured CI build identity.
set -euo pipefail

f="vendor/bliss/build/envsetup.sh"
[[ -f "$f" ]] || {
    echo "[fixups] $f not found, skipping"
    exit 0
}

python3 -I - "$f" <<'PY'
import re
import sys
from pathlib import Path

p = Path(sys.argv[1])
text = p.read_text(encoding="utf-8")

pattern = re.compile(
    r"(?ms)^function generate_host_overrides\(\)\s*\{.*?^\}"
)

matches = list(pattern.finditer(text))

if len(matches) != 1:
    raise SystemExit(
        f"::error::Expected exactly one generate_host_overrides() "
        f"in {p}; found {len(matches)}"
    )

replacement = """function generate_host_overrides() {
    export BUILD_USERNAME="${BUILD_USERNAME:-android-build}"

    if [[ -z "${BUILD_HOSTNAME:-}" ]]; then
        HEX=$(openssl rand -hex 8)
        ALPHA=$(openssl rand -hex 2)
        export BUILD_HOSTNAME="r-${HEX}-${ALPHA}"
    fi

    echo "BUILD_USERNAME=$BUILD_USERNAME"
    echo "BUILD_HOSTNAME=$BUILD_HOSTNAME"
}"""

match = matches[0]

if match.group(0) == replacement:
    print("[fixups] configured build identity already preserved")
else:
    text = text[:match.start()] + replacement + text[match.end():]
    p.write_text(text, encoding="utf-8")
    print("[fixups] Bliss build identity override fixed")
PY

bash -n "$f"
