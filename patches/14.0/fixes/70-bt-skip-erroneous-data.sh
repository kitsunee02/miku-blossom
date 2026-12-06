#!/usr/bin/env bash
# scope: all
# The old MediaTek BT firmware (connsys 0x6765) claims to support READ_DEFAULT_ERRONEOUS_DATA_REPORTING
# but answers UNKNOWN_HCI_COMMAND; the A14 stack then asserts in GetCommandOpCode() (was_validated_)
# and com.android.bluetooth crash-loops. The feature is optional, so never send the command.
# Idempotent; works on the source tree (apex is built from packages/modules/Bluetooth).
set -euo pipefail
f=packages/modules/Bluetooth/system/gd/hci/controller.cc
[[ -f "$f" ]] || { echo "[fix70] $f missing, skipping"; exit 0; }
if grep -q 'MTK: skip erroneous data reporting' "$f"; then echo "[fix70] already applied"; exit 0; fi
python3 - "$f" <<'PY'
import sys
p=sys.argv[1]; s=open(p).read()
old="    if (is_supported(OpCode::READ_DEFAULT_ERRONEOUS_DATA_REPORTING)) {"
new="    // MTK: skip erroneous data reporting (firmware answers UNKNOWN_HCI_COMMAND -> assert abort)\n    if (false && is_supported(OpCode::READ_DEFAULT_ERRONEOUS_DATA_REPORTING)) {"
assert s.count(old)==1, "anchor not found exactly once"
open(p,'w').write(s.replace(old,new))
PY
echo "[fix70] patched $f"
