#!/usr/bin/env bash
# scope: all
# KERNEL: package the Xiaomi stock 4.19.127-perf kernel (branch "stock") instead of Nadeko.
# The manifest already points the kernel project at "stock", but a resumed run uses the pinned
# manifest of the earlier run (still Nadeko), so overlay the stock files here as well. Same
# dtb/dtbo/modules in both branches; only `kernel` (and maybe headers) differ. Idempotent.
set -uo pipefail
SRC="${SRC:?SRC must be set}"
LIST="${TOUCH_LIST:-${ROM_ROOT:-$SRC/..}/touch-after-normalize.txt}"
K="device/xiaomi/blossom-kernel"
URL="${STOCK_KERNEL_URL:-https://github.com/kitsunee02/android_kernel_xiaomi_blossom}"
REF="${STOCK_KERNEL_REF:-stock}"
cd "$SRC"
[[ -d "$K" ]] || { echo "[kernel] $K not in this tree, skipping"; exit 0; }
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
if ! git clone -q --depth 1 --branch "$REF" "$URL" "$tmp/k" 2>"$tmp/err"; then
  echo "::error::could not fetch kernel branch $REF: $(head -c 300 "$tmp/err")"; exit 1
fi
rev="$(git -C "$tmp/k" rev-parse --short HEAD)"
changed=0
for f in kernel dtb.img dtbo.img; do
  if [[ ! -f "$tmp/k/$f" ]]; then echo "::error::$REF branch has no $f"; exit 1; fi
  if ! cmp -s "$tmp/k/$f" "$K/$f"; then cp -f "$tmp/k/$f" "$K/$f"; echo "$K/$f" >> "$LIST"; changed=$((changed + 1)); echo "[kernel] updated $f from $REF@$rev"; fi
done
sync_dir() {  # src dst delete(0|1): copy new/changed files, optionally delete extras; list changes
  python3 -I - "$1" "$2" "$3" "$K" "$LIST" <<'PY'
import filecmp, os, shutil, sys
src, dst, delete, k, lst = sys.argv[1:6]
n = 0
with open(lst, "a") as out:
    for root, dirs, files in os.walk(src):
        dirs[:] = [d for d in dirs if d != ".git"]
        rel = os.path.relpath(root, src)
        os.makedirs(os.path.join(dst, rel), exist_ok=True)
        for f in files:
            a, b = os.path.join(root, f), os.path.normpath(os.path.join(dst, rel, f))
            if not os.path.exists(b) or not filecmp.cmp(a, b, shallow=False):
                shutil.copy2(a, b); out.write(os.path.relpath(b, os.getcwd()) + "\n"); n += 1
    if delete == "1":
        for root, dirs, files in os.walk(dst):
            rel = os.path.relpath(root, dst)
            for f in files:
                if not os.path.exists(os.path.join(src, rel, f)):
                    os.remove(os.path.join(root, f)); n += 1
print(n)
PY
}
n="$(sync_dir "$tmp/k/modules" "$K/modules" 1 | tail -1)"; changed=$((changed + ${n:-0}))
if [[ -d "$tmp/k/headers" ]]; then n="$(sync_dir "$tmp/k/headers" "$K/headers" 0 | tail -1)"; changed=$((changed + ${n:-0})); fi
ver="$(python3 -I - "$K/kernel" <<'PY'
import gzip, re, sys, zlib
d = open(sys.argv[1], "rb").read()
try: out = gzip.decompress(d)
except Exception:
    i = d.find(b"\x1f\x8b\x08"); out = zlib.decompressobj(31).decompress(d[i:]) if i >= 0 else d
m = re.search(rb"Linux version [0-9][^\n\x00 ]*", out)
print(m.group(0).decode(errors="replace") if m else "unknown")
PY
)"
echo "[kernel] packaged kernel: $ver (branch $REF@$rev, $changed file(s) changed)"
