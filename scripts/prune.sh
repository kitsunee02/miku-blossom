#!/usr/bin/env bash
# Remove CI-unneeded clang revisions and, by default, repo git object databases.
# Set KEEP_GIT=1 if a future build step needs git history/object access.
set -euo pipefail
source "$(dirname "$0")/env.sh"
cd "$SRC"

CLANG_DIR=prebuilts/clang/host/linux-x86
if [[ -d "$CLANG_DIR" ]]; then
  # Include the Clang project's own Android.bp: it declares revisions (such as
  # the Trusty directory group) that may not be referenced by the normal build files.
  keep="$(grep -rhoE 'clang-r[0-9]+[a-z]?' build/soong build/make/core \
    build/make/target "$CLANG_DIR/Android.bp" \
    "$ROM_VENDOR_DIR/build" "$ROM_VENDOR_DIR/config" 2>/dev/null \
    | sort -u | tr '\n' ' ')"
  # Revisions the tree needs but no file names literally (Clover 16 QPR2: the Trusty dirgroup in
  # prebuilts/clang/host/linux-x86/Android.bp still stats clang-r547379), set CLANG_KEEP_EXTRA in env.sh.
  keep="$keep ${CLANG_KEEP_EXTRA:-}"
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
