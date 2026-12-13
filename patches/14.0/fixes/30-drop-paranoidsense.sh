#!/usr/bin/env bash
# scope: all
# ParanoidSense (face unlock) is not synced on this branch (device.xml removes the project and
# no matching source builds against this tree). Cherish's vendor/cherish/config/common.mk adds it
# to PRODUCT_PACKAGES, which would fail the build with "unknown module ParanoidSense".
#  1) switch the vendor switch off (also drops ro.face.sense_service and the face feature xml)
#  2) strip the module name from every product makefile, whatever the layout. Soft, idempotent.
set -euo pipefail
n=0
common=vendor/cherish/config/common.mk
if [[ -f $common ]] && grep -q '^TARGET_FACE_UNLOCK_SUPPORTED ?= true' "$common"; then
  sed -i 's/^TARGET_FACE_UNLOCK_SUPPORTED ?= true/TARGET_FACE_UNLOCK_SUPPORTED ?= false/' "$common"
  echo "[fixups] $common: TARGET_FACE_UNLOCK_SUPPORTED ?= false"
fi
while IFS= read -r f; do
  perl -pi -e 's/^[ \t]*ParanoidSense[ \t]*\\?[ \t]*\n//; s/\bParanoidSense\b//g' "$f"
  echo "[fixups] removed ParanoidSense from $f"; n=$((n+1))
done < <(find . \( -path ./out -o -path ./.repo \) -prune -o \( -name '*.mk' -o -name 'Android.mk' \) -type f -print0 \
           | xargs -0 grep -lw 'ParanoidSense' 2>/dev/null || true)
echo "[fixups] drop-paranoidsense: $n makefile(s) changed"
