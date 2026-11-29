# BlissOS (Voyager) — Redmi 9A (blossom) CI

Staged, resumable GitHub Actions build of BlissOS Android 15 for the Redmi 9A (`blossom`). This branch is created from the ROM-neutral template on `main`.

| Part | Value |
|---|---|
| ROM manifest | `https://github.com/BlissRoms/stable_releases` branch `voyager` |
| Lunch / target | `bliss_blossom-ap4a-userdebug` / `blissify` (variant `BLISS_BUILD_VARIANT=vanilla`) |
| Device sources | `manifests/15.0/device.xml` (device tree `bliss-15`, sepolicy fork, kernel, vendor blobs) |
| Fixups | `patches/15.0/fixups.sh` (Bliss maintainer string) |
| Signing | optional, see `ROM_KEYS_REPO` in `scripts/env.sh` (`vendor/bliss-priv/keys`) |

All ROM settings are in the **EDIT FOR YOUR ROM** block of `scripts/env.sh`. Workflow inputs for manifest branch, lunch and target are optional overrides.

Workflows: `build.yml` (staged build + release), `stage.yml` (one stage), `check.yml` (`m nothing`), `diag.yml` (disk usage). Run **Check ROM configuration** first, then **Build ROM**. CI-level fixes go on `main` and are merged into this branch.
