# Lilith Android 14 (lilith) — Redmi 9A (blossom) CI

> **Status:** configured, never built
>
> | | |
> |---|---|
> | Releases | none |
> | Actions history | no build runs (counted 2026-12-26; wall-clock, failed and cancelled runs included) |
>
> Lilith (Cherish-based) Android 14.
>
> Back to the [overview](../../tree/main).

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

