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

After `repo sync`, the build runs your commands: clone the key repo to `vendor/lineage-priv/keys`, venv, `pip install pyOpenSSL cryptography`, `./gen_keys.py`.

- **Stage 1** makes the keys; every later stage restores the same set (passed as the encrypted `signing-keys` run artifact), so one build never mixes keys.
- The **release** gets `bliss-keys.zip` next to the ROM zip, `boot.img` and `SHA256SUMS`. It holds `~/.android-certs` and `vendor/lineage-priv/keys`, AES-256 password-protected (password = the `KEYS_PASSPHRASE` secret; open it with 7-Zip or any unzip that supports AES). Download it and keep it (with the passphrase) somewhere safe.
- To build again with the **same keys**, run **Build ROM** with `keys_release_tag` = that release's tag. Left blank, a fresh build makes **new keys** (updates from older builds then need a wipe).
- The release is public, so the passphrase must be long and random; losing it or the file means you can never update installed devices.
