#!/usr/bin/env bash
# scope: all
# Two source errors that stop the Avium build near the end.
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

# metalava rejects the old javadoc @hide tag: use the @Hide annotation instead.
def unhide(text):
    def one(m):
        indent, comment, gap, following = m.groups()
        if not re.search(r"@hide\b", comment):
            return m.group(0)
        comment = re.sub(r"\{@hide\}|@hide\b", "", comment)
        head = following.split("{")[0].split(";")[0]
        extra = "" if re.search(r"@(android\.annotation\.)?Hide\b", head) else f"{indent}@android.annotation.Hide\n"
        return f"{indent}{comment}{gap}{extra}"
    return re.sub(r"(?m)^([ \t]*)(/\*\*(?:(?!\*/)[\s\S])*?\*/)([ \t]*\r?\n)(?=((?:.*\n){0,8}))", one, text)

rewrite("frameworks/base/telephony/java/android/telephony/SubscriptionManager.java", unhide)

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
