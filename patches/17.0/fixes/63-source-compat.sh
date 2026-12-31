#!/usr/bin/env bash
# scope: all
# The Dolby app does not compile against this tree. (The SubscriptionManager @hide fix is in post-hooks.sh.)
set -euo pipefail

python3 -I - <<'PY'
import os
import re
from pathlib import Path

touched = []

def rewrite(path, edit):
    p = Path(path)
    if not p.is_file():
        return
    old = p.read_bytes().decode("utf-8")  # keep CRLF line endings
    new = edit(old)
    if new != old:
        p.write_bytes(new.encode("utf-8"))
        touched.append(path)
        print(f"[source-compat] patched {path}")

# The Dolby app predates the Compose Material3 version in this tree.
dolby = "hardware/dolby/LunarisDolby/src/org/lunaris/dolby/ui/"
rewrite(dolby + "components/FloatingNavToolbar.kt",
        lambda t: re.sub(r"[ \t]*shapes = ToggleButtonDefaults\.shapes\([^()]*\),\r?\n", "", t))
rewrite(dolby + "screens/ModernEqualizerScreen.kt",
        lambda t: t.replace(".menuAnchor()",
                            ".menuAnchor(androidx.compose.material3.ExposedDropdownMenuAnchorType.PrimaryNotEditable)"))

root = os.environ.get("ROM_ROOT")
if root and touched:
    with open(os.path.join(root, "touch-after-normalize.txt"), "a") as out:
        out.write("".join(t + "\n" for t in touched))
PY
