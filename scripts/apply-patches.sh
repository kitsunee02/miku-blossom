#!/usr/bin/env bash
# Apply CI patches/overrides, then source envsetup once so the device's
# vendorsetup.sh can run patch_camera.sh and applyPatches.sh before git pruning.
set -euo pipefail
source "$(dirname "$0")/env.sh"
cd "$SRC"

PDIR="$REPO_DIR/patches/$ROM_VERSION"
if [[ -d "$PDIR" ]]; then
  while IFS= read -r -d '' patch_file; do
    relative="${patch_file#"$PDIR"/}"
    project="$(dirname "$relative")"
    if git -C "$project" apply --reverse --check "$patch_file" >/dev/null 2>&1; then
      echo "[patch] already applied: $relative"
    elif git -C "$project" apply --whitespace=nowarn "$patch_file"; then
      echo "[patch] applied: $relative"
    else
      echo "::error::failed to apply patch: $relative"
      exit 1
    fi
  done < <(find "$PDIR" -type f -name '*.patch' -print0 | sort -z)
fi

ODIR="$REPO_DIR/overrides/$ROM_VERSION"
if [[ -d "$ODIR" ]] && [[ -n "$(find "$ODIR" -type f ! -name .gitkeep -print -quit)" ]]; then
  rsync -a --exclude .gitkeep "$ODIR/" "$SRC/"
  echo "[override] copied overrides/$ROM_VERSION"
fi

HOOK="$PDIR/fixups.sh"
# Check for a regular file, not executable permission: GitHub contents API
# created scripts may have mode 100644. Explicitly run through bash.
if [[ -f "$HOOK" ]]; then
  echo "[fixups] running $HOOK"
  SRC="$SRC" bash "$HOOK"
else
  echo "[fixups] no hook found at $HOOK"
fi

# Blossom's vendorsetup.sh invokes applyPatches.sh whenever envsetup is sourced.
# We need those patches once, while project Git metadata still exists; lunch sources
# envsetup again after prune.sh has removed .repo/project-objects and .repo/projects.
# Install a persistent guard before the first source, then mark it complete afterwards.
VENDORSETUP="$SRC/device/xiaomi/blossom/vendorsetup.sh"
DEVICE_PATCH_HOOK="$SRC/device/xiaomi/blossom/applyPatches.sh"
VENDOR_HOOK_MARKER="$SRC/.repo/.blossom-ci-vendor-hooks-applied"

if [[ -f "$VENDORSETUP" ]]; then
  python3 - "$VENDORSETUP" "$DEVICE_PATCH_HOOK" <<'PY'
import sys
from pathlib import Path

vendorsetup = Path(sys.argv[1])
patch_hook = Path(sys.argv[2])

guard_marker = "BLOSSOM_CI_VENDOR_HOOK_GUARD"
guard = (
    "# BLOSSOM_CI_VENDOR_HOOK_GUARD: the hook ran before CI pruned repo metadata.\n"
    'if [[ -f "$(gettop)/.repo/.blossom-ci-vendor-hooks-applied" ]]; then\n'
    "    return 0\n"
    "fi\n\n"
)

vendor_text = vendorsetup.read_text(encoding="utf-8")
if guard_marker not in vendor_text:
    vendorsetup.write_text(guard + vendor_text, encoding="utf-8")
    print("[device] installed one-shot vendorsetup guard")
else:
    print("[device] one-shot vendorsetup guard already present")

# The upstream hook used to retry git am --skip forever. Bound retries to the
# number of patch files and stop when Git has no active am session.
patch_marker = "BLOSSOM_CI_BOUNDED_GIT_AM"
old = 'git am "$patchesDir/$pdir"/*.patch || while ! git am --skip ; do : ; done'
new = """# BLOSSOM_CI_BOUNDED_GIT_AM
  if ! git am "$patchesDir/$pdir"/*.patch; then
    patch_count=$(find "$patchesDir/$pdir" -maxdepth 1 -type f -name '*.patch' | wc -l)
    skipped=0
    while (( skipped < patch_count )); do
      skipped=$((skipped + 1))
      if git am --skip; then
        break
      fi
      am_state=$(git rev-parse --git-path rebase-apply 2>/dev/null) || {
        echo "::error::git am failed without an active repository/am session in $pdir"
        exit 1
      }
      if [[ ! -d "$am_state" ]]; then
        echo "::error::git am --skip failed and no active am session remains in $pdir"
        exit 1
      fi
    done
    am_state=$(git rev-parse --git-path rebase-apply 2>/dev/null) || {
      echo "::error::cannot inspect git am state in $pdir"
      exit 1
    }
    if [[ -d "$am_state" ]]; then
      echo "::error::git am could not finish after $patch_count bounded skip attempts in $pdir"
      git am --abort || true
      exit 1
    fi
  fi"""
if patch_marker not in patch_hook.read_text(encoding="utf-8"):
    patch_text = patch_hook.read_text(encoding="utf-8")
    if old not in patch_text:
        raise SystemExit(
            f"::error::unexpected applyPatches.sh format; cannot safely harden {patch_hook}"
        )
    patch_hook.write_text(patch_text.replace(old, new, 1), encoding="utf-8")
    print("[device] bounded git am retry loop")
else:
    print("[device] bounded git am retry already present")
PY
fi

# Run device setup hooks exactly once before prune.sh removes project Git metadata.
cd "$SRC"
if [[ -f build/envsetup.sh ]]; then
  env_log="$ROM_ROOT/envsetup-prep.log"
  if ! (set +u; source build/envsetup.sh) >"$env_log" 2>&1; then
    tail -n 160 "$env_log" || true
    echo "::error::sourcing build/envsetup.sh failed while applying device setup hooks"
    exit 1
  fi
  if [[ -f "$VENDORSETUP" ]]; then
    touch "$VENDOR_HOOK_MARKER"
    echo "[device] vendorsetup hooks completed; later envsetup calls will skip reapplying patches"
  fi
  echo "[device] build/envsetup.sh sourced; vendorsetup hooks have run"
fi
