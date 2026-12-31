#!/usr/bin/env bash
# Remove CI-unneeded clang revisions and, by default, repo git object databases.
# Set KEEP_GIT=1 if a future build step needs git history/object access.
set -euo pipefail
source "$(dirname "$0")/env.sh"
cd "$SRC"

CLANG_DIR=prebuilts/clang/host/linux-x86
if [[ -d "$CLANG_DIR" ]]; then
  keep="$(grep -rhoE 'clang-r[0-9]+[a-z]?' \
      build/soong \
      build/make/core \
      build/make/target \
      "$CLANG_DIR/Android.bp" \
      "$ROM_VENDOR_DIR/build" \
      "$ROM_VENDOR_DIR/config" 2>/dev/null \
      | sort -u | tr '\n' ' ')"
  echo "[prune] clang revisions to keep: ${keep} clang-stable"
  for dir in "$CLANG_DIR"/clang-r*; do
    [[ -d "$dir" ]] || continue
    name="$(basename "$dir")"
    [[ " $keep " == *" $name "* ]] && continue
    echo "[prune] removing $dir ($(du -sh "$dir" | cut -f1))"
    rm -rf "$dir"
  done
fi

if [[ "${KEEP_GIT:-0}" != 1 ]]; then
  echo "[prune] removing .repo project object stores"
  du -sh .repo/project-objects .repo/projects 2>/dev/null || true
  rm -rf .repo/project-objects .repo/projects
fi

df -h "$ROM_ROOT"
sudo btrfs filesystem usage -T "$ROM_ROOT" 2>/dev/null | head -8 || true

# Drop source directories blossom does not need, but only the ones that nothing
# else in the tree references (see scripts/trim.py). Set TRIM=0 to skip.
if [[ "${TRIM:-1}" == 1 ]]; then
  mkdir -p "$ROM_ROOT/diagnostics"
  python3 "$REPO_DIR/scripts/trim.py" "$SRC" "$REPO_DIR/manifests/$ROM_VERSION/trim.list" \
    --apply --report "$ROM_ROOT/diagnostics/trim-report.txt"
  df -h "$ROM_ROOT"
fi

# Zip-only run (see package-only.sh): nothing is compiled, so drop the big source trees packaging never reads
# BEFORE the large out/ is downloaded and restored. Kept: build, system, device, vendor, prebuilts/jdk and
# prebuilts/build-tools.
if [[ -f "$REPO_DIR/patches/$ROM_VERSION/package-only" ]]; then
  echo "[prune] zip-only run: removing source that packaging does not read"
  rm -rf external frameworks packages cts test toolchain developers development kernel \
    prebuilts/{clang,rust,sdk,module_sdk,go,gcc,android-emulator}
  df -h "$ROM_ROOT"
fi
