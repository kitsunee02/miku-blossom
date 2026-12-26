# Project Clover Android 16 QPR2 (16-qpr2) — Redmi 9A (blossom) CI

> **Status:** built, the most worked-on branch
>
> | | |
> |---|---|
> | Releases | 6 releases (4 gms, 2 labelled vanilla) |
> | Actions history | 14 build runs, 4 succeeded, about 78 h (counted 2026-12-26; wall-clock, failed and cancelled runs included) |
>
> Uses the nadeko kernel (the stock one does not boot). `WITH_GMS=false` makes the vanilla variant; the first release labelled vanilla was really a GMS build because Clover defaults `WITH_GMS` to true. libnvram needs a shim on Android 16: shipping it through the build hangs Soong, so fix 45 is disabled and a flashable zip is used from recovery.
>
> Back to the [overview](../../tree/main).

Staged, resumable GitHub Actions build of Project Clover for the Redmi 9A (`blossom`). This branch is created from the ROM-neutral template on `main`.

| Part | Value |
|---|---|
| ROM manifest | `https://github.com/The-Clover-Project/manifest` branch `16-qpr2` (AOSP `android-16.0.0_r4` + Lineage 23.2 and Clover repos) |
| Lunch / target | `clover_blossom-bp4a-userdebug` / `clover` (`mka clover`), from `buildflags.txt` |
| Device sources | `manifests/16.0/device.xml`: device tree `kitsunee02/android_device_xiaomi_blossom` branch `clover-16`, sepolicy, MiuiCamera, hardware, kernel headers, vendor blobs (same set as `kitsunee02/local_manifests` branch `a16-cvr`) |
| Product | `clover_blossom` ships in the device tree; fix 12 only generates it from `lineage_blossom` if a tree lacks it |
| Signing | your `android_vendor_lineage-priv_keys` -> `vendor/lineage-priv/keys` + `gen_keys.py` (your dt includes `vendor/lineage-priv/keys/keys.mk` itself); keys kept as encrypted `signing-keys` artifact |

ROM identity (name, manifest, release prefix, keys) is in the **EDIT FOR YOUR ROM** block of `scripts/env.sh`.

Workflows: `build.yml` (staged build + release), `stage.yml` (one stage), `check.yml` (`m nothing`), `diag.yml` (disk usage). Run **Check ROM configuration** first, then **Build ROM**. CI-level fixes go on `main` and are merged into this branch.

## Variants (vanilla / gms)

`buildflags.txt` maps the workflow `variant` input: `vanilla` = plain Clover, `gms` = `WITH_GMS=true` (`vendor/gms` is in the Clover manifest). Clover has no microg mode, so `microg` builds like `vanilla`.

## Signing

After `repo sync`, the build runs your commands: clone the key repo to `vendor/lineage-priv/keys`, venv, `pip install pyOpenSSL cryptography`, `./gen_keys.py`.

- **Stage 1** makes the keys; every later stage restores the same set (passed as the encrypted `signing-keys` run artifact), so one build never mixes keys.
- The **release** gets `<release-prefix>-keys.7z` next to the ROM zip, `boot.img` and `SHA256SUMS`. It holds `~/.android-certs` and `vendor/lineage-priv/keys`, AES-256 encrypted incl. file names (password = the `KEYS_PASSPHRASE` secret; open it with 7-Zip: `7z x <release-prefix>-keys.7z`). Download it and keep it (with the passphrase) somewhere safe.
- To build again with the **same keys**, run **Build ROM** with `keys_release_tag` = that release's tag. Left blank, a fresh build makes **new keys** (updates from older builds then need a wipe).
- The release is public, so the passphrase must be long and random; losing it or the file means you can never update installed devices.

## Telegram delivery (existing kitsunee02_bot)

When a build stage finishes the ROM, that same stage runner publishes the GitHub Release and then sends the ROM to Telegram. No permanent server, Tailscale connection, or second bot is used. The Python `bot.py` polling process is not started; the workflow uses the existing `kitsunee02_bot` token directly.

Add these repository Actions secrets:

| Secret | Value |
|---|---|
| `TELEGRAM_BOT_TOKEN` | The existing token from `kitsunee02_bot` / BotFather |
| `TELEGRAM_CHAT_ID` | Numeric ID of the target Telegram group |
| `TELEGRAM_API_ID` | Your Telegram API ID from `my.telegram.org` |
| `TELEGRAM_API_HASH` | Your Telegram API hash from `my.telegram.org` |
| `BOT_REPO_READ_TOKEN` | Fine-grained GitHub token with **Contents: Read-only** access to `kitsunee02_bot` (the repository is private and contains the existing `telegram-bot-api` executable) |

The upload step starts the existing Local Bot API executable temporarily on the build runner, sends the ROM with the build history, workflow URL, start/finish timestamps, and elapsed workflow runtime in the ROM message caption, then sends `boot.img`. (If a release has both a ROM zip and a byte-identical `*-ota.zip`, only the ROM zip is sent.) Encrypted `*-keys.7z` files are never sent. If a stage fails, available compiler/Soong/diagnostic logs are packaged as `error-stage-N.zip` and sent instead; if no log files exist, no error file is sent.

The uploader uses the existing manual uploader's conservative `1,950,000,000` byte per-part size. Larger files are split into numbered parts. The temporary Local Bot API logs the same bot out before the runner exits so a later workflow run can use the token from its own temporary runner.

**One-time Bot API migration:** Telegram requires a bot to be logged out from the hosted Bot API before its first use on a Local Bot API server. If this bot has not already been migrated, run `python3 scripts/logout-hosted.py` from the `kitsuneee02_bot` checkout using its existing `config.env`. If it was previously authenticated on a different Local Bot API server, call `logOut` on that old local endpoint before switching. Do not run the hosted logout on every build.

The workflow uses the existing private `kitsuneee02_bot` repository's `telegram-bot-api` binary, so `BOT_REPO_READ_TOKEN` is needed only to fetch that executable. Telegram upload failures do not fail the ROM compilation/release job; they are reported in the Actions log.

