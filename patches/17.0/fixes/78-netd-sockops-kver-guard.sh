#!/usr/bin/env bash
# scope: all
# Android 17 QPR2/26Q4 requests netd SOCK_OPS on all kernels, but netd.c
# only defines SOCK_OPS program variants with min_kver 5.15. On 5.10 the
# loader correctly skips the program; netd must skip both attach and query too.
set -euo pipefail

python3 -I - <<'PY'
from pathlib import Path

p = Path("packages/modules/Connectivity/bpf/netd/BpfHandler.cpp")
if not p.is_file():
    raise SystemExit(f"::error::{p} is missing; refusing to build without the SOCK_OPS guard")

old = "if (isAtLeast26Q4 || (isAtLeast26Q2 && isAtLeastKernelVersion(6, 1))) {"
new = """if (isAtLeastKernelVersion(5, 15) &&
        (isAtLeast26Q4 || (isAtLeast26Q2 && isAtLeastKernelVersion(6, 1)))) {"""

s = p.read_text(encoding="utf-8")
old_count = s.count(old)
new_count = s.count(new)

if old_count == 2 and new_count == 0:
    s = s.replace(old, new)
    p.write_text(s, encoding="utf-8")
    print("[fixups] BpfHandler: added the 5.15 minimum to both SOCK_OPS attach/query gates")
elif old_count == 0 and new_count == 2:
    print("[fixups] BpfHandler: SOCK_OPS 5.15 guard already applied")
else:
    raise SystemExit(
        "::error::BpfHandler SOCK_OPS conditions differ from the reviewed source "
        f"(unpatched={old_count}, patched={new_count}); inspect Avium source before continuing"
    )
PY
