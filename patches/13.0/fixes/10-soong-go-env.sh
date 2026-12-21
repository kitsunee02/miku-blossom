
#!/usr/bin/env bash
# scope: all
# Forward Go runtime memory settings to the Soong bootstrap process.
set -euo pipefail

FILE="$SRC/build/soong/ui/build/soong.go"

if [[ ! -f "$FILE" ]]; then
    echo "::error::Soong UI source not found: $FILE" >&2
    exit 1
fi

python3 - "$FILE" <<'PY'
import re
import sys
from pathlib import Path

path = Path(sys.argv[1])
source = path.read_text(encoding="utf-8")

marker = "invocationEnv := make(map[string]string)"
patch_marker = "CI_GOMEMLIMIT_ENV_FORWARDING"

if patch_marker in source:
    print("[fixups] Soong Go memory environment forwarding already applied")
    raise SystemExit(0)

if marker not in source:
    raise SystemExit("::error::Expected invocationEnv initialization not found in soong.go")

if not re.search(r'(?m)^\s*"os"\s*$', source):
    raise SystemExit("::error::Expected os import not found in soong.go")

if not re.search(r'(?m)^[ \t]*Env:[ \t]*invocationEnv,[ \t]*$', source):
    raise SystemExit("::error::PrimaryBuilderInvocation Env field not found in soong.go")

replacement = (
    marker + "\n\n"
    + "\t// CI_GOMEMLIMIT_ENV_FORWARDING\n"
    + "\t// Pass Go runtime limits through Blueprint's sanitized env -i invocation.\n"
    + "\tfor _, key := range []string{\"GOMEMLIMIT\", \"GOGC\"} {\n"
    + "\t\tif value := os.Getenv(key); value != \"\" {\n"
    + "\t\t\tinvocationEnv[key] = value\n"
    + "\t\t}\n"
    + "\t}"
)

source = source.replace(marker, replacement, 1)
path.write_text(source, encoding="utf-8")

print("[fixups] forwarded GOMEMLIMIT and GOGC to soong_build")
PY
