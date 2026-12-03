
#!/usr/bin/env bash
# scope: all
# Forward Go runtime memory settings to the Soong bootstrap process.
set -euo pipefail

FILE="$SRC/build/soong/ui/build/soong.go"

if [[ ! -f "$FILE" ]]; then
    echo "::error::Soong UI source not found: $FILE"
    exit 1
fi

python3 - "$FILE" <<'PY'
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
    raise SystemExit(
        "::error::Expected invocationEnv initialization not found in soong.go"
    )

if "Env: invocationEnv" not in source:
    raise SystemExit(
        "::error::PrimaryBuilderInvocation does not expose Env: invocationEnv"
    )

replacement = '''invocationEnv := make(map[string]string)

    // CI_GOMEMLIMIT_ENV_FORWARDING
    // Bootstrap invokes soong_build using env -i.
    // Explicitly forward Go runtime settings.
    for _, key := range []string{"GOMEMLIMIT", "GOGC"} {
        if value := os.Getenv(key); value != "" {
            invocationEnv[key] = value
        }
    }'''

source = source.replace(marker, replacement, 1)
path.write_text(source, encoding="utf-8")

print("[fixups] forwarded GOMEMLIMIT and GOGC to soong_build")
PY
