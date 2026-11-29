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

## Signing (one-time setup)

1. Add repository secrets `KEYS_TOKEN` (fine-grained token, read access to your private keys repo) and `KEYS_PASSPHRASE` (a long random passphrase).
2. Run **Generate signing keys** once. It runs your `gen_keys.py`, packs `~/.android-certs` and the keys dir into `bliss-keys.zip.gpg` (encrypted) and uploads it as an artifact.
3. Download it, commit it to the root of the private keys repo, keep an offline copy plus the passphrase.
4. Uncomment the three `ROM_KEYS_*` lines in `scripts/env.sh`. Every build now restores the same keys, so updates are dirty-flashable.
