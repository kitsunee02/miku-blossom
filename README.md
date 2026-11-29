# Redmi 9A (blossom) ROM CI — template

Staged, resumable GitHub Actions build for the Redmi 9A (`blossom`). **`main` is a ROM-neutral template.** Each ROM lives on its own branch created from it.

## Branches

| Branch | Purpose |
|---|---|
| `main` | this template (no ROM-specific settings) |
| `hsin` | HsinOS build config (separate branch; older layout) |
| `bliss-15` | BlissOS (Voyager) build config |

## Starting a new ROM branch

1. `git checkout -b <rom> main`
2. Edit the block marked **EDIT FOR YOUR ROM** in `scripts/env.sh`: ROM name, manifest URL and branch, product, lunch combo, make target, release prefix, vendor dir, optional roomservice and extra exports.
3. Put the device sources in `manifests/15.0/device.xml` (device tree, vendor blobs, kernel, sepolicy, HALs). Use `remove.xml` / `trim.list` only if you need them.
4. Add source fixups to `patches/15.0/fixups.sh` (or `*.patch` files per project, or files under `overrides/15.0/` copied over the tree). Record each fix in the ROM's ledger and never use `ALLOW_MISSING_DEPENDENCIES`.
5. Run **Check ROM configuration** (`m nothing`), fix what it reports, then run **Build ROM**.

Workflow inputs for manifest branch, lunch combo and make target are optional overrides; blank uses `scripts/env.sh`.

## Workflows

- `build.yml`: full staged build, artifact and GitHub Release (title and tag come from `ROM_NAME` / `ROM_RELEASE_PREFIX`).
- `stage.yml`: reusable stage; restores `out/`, syncs the pinned revisions, builds until its time budget ends, hands `out/` to the next stage.
- `check.yml`: sync, patches, lunch, `m nothing` only.
- `diag.yml`: report source and `.repo` disk usage.

Fixes to the CI itself (resume logic, keep-going builds, packing `out/` on failure) belong on `main`; merge `main` into the ROM branches afterwards.

## Why the stages work

Each GitHub-hosted runner is temporary. A later stage re-syncs the exact commits recorded in `pinned.xml`, restores the previous `out/`, sets source mtimes to a fixed old timestamp and continues the same make target. `out/` is compressed with zstd and split into 1.9 GB chunks for artifact upload (3-day retention). A failed or timed-out stage also uploads `out/`, so a resume run can continue from it (`resume_run_id`, `resume_from_stage`, `resume_manifest_run_id`).
