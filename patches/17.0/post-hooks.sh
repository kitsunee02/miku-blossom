#!/usr/bin/env bash
# Runs from the source root AFTER build/envsetup.sh, i.e. after the device tree's vendorsetup.sh has applied its
# own patches. Its getSimStateForSlotIndex patch adds an old-style @hide javadoc tag that metalava rejects.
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

root = os.environ.get("ROM_ROOT")
if root and touched:
    with open(os.path.join(root, "touch-after-normalize.txt"), "a") as out:
        out.write("".join(t + "\n" for t in touched))
PY
