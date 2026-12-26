# BlissOS Android 16 (refs/tags/v19.1-stable-waterlily) — Redmi 9A (blossom) CI

> **Status:** configured, never built
>
> | | |
> |---|---|
> | Releases | none |
> | Actions history | no build runs (counted 2026-12-26; wall-clock, failed and cancelled runs included) |
>
> Pinned to the `v19.1-stable-waterlily` tag.
>
> Back to the [overview](../../tree/main).

Staged, resumable GitHub Actions build of BlissOS for the Redmi 9A (`blossom`). This branch is created from the ROM-neutral template on `main`.

| Part | Value |
|---|---|
| ROM manifest | `https://github.com/BlissRoms/stable_releases` branch/tag `refs/tags/v19.1-stable-waterlily` |
| Lunch / target | `bliss_blossom-bp2a-userdebug` / `blissify` (from `buildflags.txt`) |
| Device sources | `manifests/16.0/device.xml` (device tree, sepolicy, hardware, kernel, vendor blobs) |
| Signing | your `android_vendor_lineage-priv_keys` -> `vendor/lineage-priv/keys` + `gen_keys.py`, keys kept as encrypted `signing-keys` artifact |

ROM identity (name, manifest, release prefix, keys) is in the **EDIT FOR YOUR ROM** block of `scripts/env.sh`.

Workflows: `build.yml` (staged build + release), `stage.yml` (one stage), `check.yml` (`m nothing`), `diag.yml` (disk usage). Run **Check ROM configuration** first, then **Build ROM**. CI-level fixes go on `main` and are merged into this branch.

## Variants (vanilla / microg / gms)

**Build ROM** has a `variant` choice. `buildflags.txt` maps it to what the device tree would otherwise need:

| variant | exports | same as |
|---|---|---|
| `vanilla` | `BLISS_BUILD_VARIANT=vanilla` | `blissify blossom` |
| `microg` | `BLISS_BUILD_VARIANT=microg` | `blissify -m blossom` |
| `gms` | `BLISS_BUILD_VARIANT=gapps`, `WITH_GMS=true`, GApps vars (see `buildflags.txt`) | `blissify -g blossom` |

`buildflags.txt` is read by `scripts/env.sh` before lunch and the build. `[all]` applies to every build (username, hostname, make target), `[vanilla]`/`[microg]`/`[gms]` are added on top, and a workflow input (`lunch_target`, `build_target`) always wins. Add any flag you want as `KEY=VALUE`. Releases, artifacts and Telegram captions carry the variant name.

Fixes in `patches/16.0/fixes/*.sh` have a `# scope:` line: `all` runs always, `nogms` is skipped for `gms` builds (`WITH_GMS=true` or `BLISS_BUILD_VARIANT=gapps`). A fix whose target code is missing in this Bliss version prints a warning and is skipped. `SKIP_FIXES="30 40"` skips fixes by number.

## Signing

After `repo sync`, the build runs your commands: clone the key repo to `vendor/lineage-priv/keys`, venv, `pip install pyOpenSSL cryptography`, `./gen_keys.py`.

- **Stage 1** makes the keys; every later stage restores the same set (passed as the encrypted `signing-keys` run artifact), so one build never mixes keys.
- The **release** gets `bliss-keys.7z` next to the ROM zip, `boot.img` and `SHA256SUMS`. It holds `~/.android-certs` and `vendor/lineage-priv/keys`, AES-256 encrypted incl. file names (password = the `KEYS_PASSPHRASE` secret; open it with 7-Zip: `7z x bliss-keys.7z`). Download it and keep it (with the passphrase) somewhere safe.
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

