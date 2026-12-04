#!/usr/bin/env bash
# Keep only out/ and split a zstd-compressed tar into upload-friendly chunks.
set -euo pipefail
source "$(dirname "$0")/env.sh"
cd "$SRC"
[[ -d out ]] || { echo "[pack] no out/ to pack"; exit 0; }
find . -mindepth 1 -maxdepth 1 ! -name out -exec rm -rf {} +
mkdir -p "$ROM_ROOT/diagnostics"
cp -f out/error.log out/soong.log "$ROM_ROOT/diagnostics/" 2>/dev/null || true
rm -f out/error.log out/verbose.log* out/soong.log 2>/dev/null || true
mkdir -p "$ROM_ROOT/parts"
df -h "$ROM_ROOT"
# Remove runtime-only Unix sockets created by the Android path interposer.
# Sockets cannot be archived and prevent tar --remove-files from removing out/
# ("tar: out: Cannot rmdir: Directory not empty", exit 2 -> the whole stage was lost).
find out -type s -delete
# --remove-files deletes each file once it is in the stream, so out/ and its tarball never
# both sit on the disk in full (out/ ~55G + parts ~46G overran the 102G volume).
tar -C "$SRC" --remove-files -cf - out | zstd -T0 -3 -q | split -b 1900M - "$ROM_ROOT/parts/out.tar.zst."
rm -rf "$SRC/out"
ls -lh "$ROM_ROOT/parts"
du -sh "$ROM_ROOT/parts"
