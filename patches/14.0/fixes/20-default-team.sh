#!/usr/bin/env bash
# scope: all
# LineageOS lineage-21.0 tips (packages/modules/common, system/bpf, hardware/google/graphics)
# use `default_team:` in package{} blocks, a Soong property that Cherish's build/soong
# (uqpr2, May 2024) does not know: 'unrecognized property "default_team"'. It is team
# metadata only, so drop those lines. Soft and idempotent.
set -euo pipefail
n=0
while IFS= read -r f; do
  sed -i '/^[[:space:]]*default_team:[[:space:]]*"[^"]*",\?[[:space:]]*$/d' "$f"
  n=$((n+1))
done < <(find . \( -path ./out -o -path ./.repo \) -prune -o -name Android.bp -type f -print0 \
           | xargs -0 grep -l '^[[:space:]]*default_team:' 2>/dev/null || true)
echo "[fixups] default_team: removed from $n Android.bp file(s)"
