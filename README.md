# BlissOS (Voyager) — Redmi 9A (blossom) CI

Staged, resumable GitHub Actions build of BlissOS Android 15 for the Redmi 9A (`blossom`). This branch is created from the ROM-neutral template on `main`.

| Part | Value |
|---|---|
| ROM manifest | `https://github.com/BlissRoms/stable_releases` branch `voyager` |
| Lunch / target | `bliss_blossom-ap4a-userdebug` / `blissify` (variant `BLISS_BUILD_VARIANT=vanilla`) |
| Device sources | `manifests/15.0/device.xml` (device tree `bliss-15`, sepolicy fork, kernel, vendor blobs) |
| Fixups | `patches/15.0/fixups.sh` (Bliss maintainer string) |
| Signing | your `android_vendor_lineage-priv_keys` -> `vendor/lineage-priv/keys` + `gen_keys.py`, keys kept as encrypted `signing-keys` artifact |

All ROM settings are in the **EDIT FOR YOUR ROM** block of `scripts/env.sh`. Workflow inputs for manifest branch, lunch and target are optional overrides.

Workflows: `build.yml` (staged build + release), `stage.yml` (one stage), `check.yml` (`m nothing`), `diag.yml` (disk usage). Run **Check ROM configuration** first, then **Build ROM**. CI-level fixes go on `main` and are merged into this branch.


## Signing

After `repo sync`, the build runs exactly your commands: clone the key repo to `vendor/lineage-priv/keys`, venv, `pip install pyOpenSSL cryptography`, `./gen_keys.py`.

- **Stage 1** generates the keys (or restores them, see below); **later stages restore the same keys** so one build is never signed with mixed keys.
- `~/.android-certs` + `vendor/lineage-priv/keys` are zipped and encrypted (passphrase = repository secret `KEYS_PASSPHRASE`) into the run artifact **`signing-keys`** (kept 30 days). The repo is public, so never upload them unencrypted.
- **Download that artifact and keep it** (plus the passphrase). To build again with the same keys, start **Build ROM** with `keys_run_id` = the run ID that has the artifact; if the run is older than 30 days, re-publish the file in a new run (ask for help) or keep the keys elsewhere.
- Without `keys_run_id` a fresh build generates **new keys** (updates from older builds then need a wipe).
