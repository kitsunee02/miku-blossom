
#!/usr/bin/env bash
# scope: all
# Apply a Go runtime memory cap inside the stock AOSP soong_build binary.
set -euo pipefail

FILE="$SRC/build/soong/cmd/soong_build/main.go"

if [[ ! -f "$FILE" ]]; then
    echo "::error::Soong entrypoint not found: $FILE" >&2
    exit 1
fi

python3 - "$FILE" <<'PY'
import re
import sys
from pathlib import Path

path = Path(sys.argv[1])
source = path.read_text(encoding="utf-8")
marker = "CI_SOONG_RUNTIME_MEMORY_LIMIT"

if marker in source:
    if ("debug.SetMemoryLimit(7 << 30)" not in source
            or "debug.SetGCPercent(50)" not in source):
        raise SystemExit(
            "::error::Soong memory marker exists but calls are incomplete"
        )
    print("[fixups] Soong runtime memory limit already applied")
    raise SystemExit(0)

if not re.search(r'(?m)^import[ \t]*\([ \t]*$', source):
    raise SystemExit("::error::Soong main.go import block not found")

if '"fmt"' not in source or '"os"' not in source:
    raise SystemExit("::error::Expected fmt/os imports not found")

if not re.search(r'(?m)^func main\(\) \{[ \t]*\r?\n', source):
    raise SystemExit("::error::Soong main() function not found")

if not re.search(r'(?m)^[ \t]*"runtime/debug"[ \t]*$', source):
    os_match = re.search(r'(?m)^([ \t]*)"os"[ \t]*$', source)
    if not os_match:
        raise SystemExit("::error::Could not locate os import")

    pos = os_match.end()
    source = (
        source[:pos]
        + "\n"
        + os_match.group(1)
        + '"runtime/debug"'
        + source[pos:]
    )

# Recalculate the main() position after modifying the import block.
main_match = re.search(r'(?m)^func main\(\) \{[ \t]*\r?\n', source)
if not main_match:
    raise SystemExit("::error::Soong main() function not found after import update")

snippet = (
    "\t// " + marker + "\n"
    "\tdebug.SetMemoryLimit(7 << 30)\n"
    "\tdebug.SetGCPercent(50)\n"
    '\tfmt.Fprintln(os.Stderr, "[soong-memory] applied: Go runtime limit=7GiB, GC percent=50")\n'
)

source = source[:main_match.end()] + snippet + source[main_match.end():]
path.write_text(source, encoding="utf-8")

print("[fixups] applied 7GiB Go runtime memory limit and GOGC=50 directly in soong_build")
PY
