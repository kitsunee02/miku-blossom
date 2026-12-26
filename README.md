# LineageOS 21 (lineage-21) - blossom CI

> **Status:** configured, never built
>
> | | |
> |---|---|
> | Releases | none |
> | Actions history | no build runs (counted 2026-12-26; wall-clock, failed and cancelled runs included) |
>
> LineageOS 21 (Android 14).
>
> Back to the [overview](../../tree/main).

Plain LineageOS 21 (`LineageOS/android` `lineage-21.0`, product `lineage_blossom`, target `bacon`).
Nothing is pinned and the device tree repo is not edited for CI: tree changes are made at build time by
`patches/14.0/fixes/*.sh` (05 device tree edits, 10 soong go env, 20 sepolicy iso9660, 50 build-manifest,
60 drop vendor mtkpower/HIDL supplicant blobs, 70 Bluetooth erroneous-data-reporting skip).
Device tree: `kitsunee02/device_xiaomi_blossom` branch `lineage-21`; add new tree edits to fix 05.
Lineage has no Google Wallpaper app, so there is no Cinematic wallpaper here.

---

# BlissOS Android 14 (universe) — Redmi 9A (blossom) CI

Staged, resumable GitHub Actions build of BlissOS for the Redmi 9A (`blossom`).

| Part | Value |
|---|---|
| ROM manifest | `https://github.com/BlissRoms/stable_releases` branch `universe` (AOSP android-14.0.0_r67) |
| Lunch / target | `bliss_blossom-ap2a-userdebug` / `blissify` (from `buildflags.txt`) |
| Device sources | `manifests/14.0/device.xml`: device tree branch `bliss-14` (must exist and define product `bliss_blossom`), sepolicy/vendor `fourteen`, hardware `fourteen`, kernel `stock` |
| Signing | your `android_vendor_lineage-priv_keys` -> `vendor/lineage-priv/keys` + `gen_keys.py`, keys kept as encrypted `signing-keys` artifact |

ROM identity is in the **EDIT FOR YOUR ROM** block of `scripts/env.sh`. Workflows: `build.yml` (staged build + release), `stage.yml` (one stage), `check.yml` (`m nothing`), `diag.yml`. Run **Check ROM configuration** first, then **Build ROM**.

## Pipeline order (disk)

repo sync (no swap yet) -> purge: unused clang revisions, `.repo` object stores, `trim.list` directories -> restore `out/` from the previous stage -> swap -> build. Same flow as the other Bliss branches.

## Variants (vanilla / microg / gms)

| variant | exports | same as |
|---|---|---|
| `vanilla` | `BLISS_BUILD_VARIANT=vanilla` | `blissify blossom` |
| `microg` | `BLISS_BUILD_VARIANT=microg` (needs `vendor/microg`, not in the universe manifest) | `blissify -m blossom` |
| `gms` | `BLISS_BUILD_VARIANT=gapps` (vendor/gapps) | `blissify -g blossom` |

Fixes in `patches/14.0/fixes/*.sh` have a `# scope:` line (`all`, `nogms`, `baked`). Android 14 has no soong fsgen, no build-manifest task and the stock 4.19 kernel is native, so the Android 15/17 fixes (fsgen, system_ext multilib, duplicate modules, kernel gates) are intentionally not carried over. Only `50-build-manifest` (skips itself when the ROM has no such task) and `05-microg-check` remain. Add a fix here when a build shows a recurring error.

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

## Stock-kernel (4.19) fixes for Android 17

Applied from `patches/17.0/fixes/` after sync, without touching your device tree:

| fix | scope | what |
|---|---|---|
| `70-bionic-cloexec-fallback` | all | hotspot: `close_range()` ENOSYS falls back to fcntl, so dnsmasq/clatd start |
| `71-tether-bpf-offload-off` | all | hotspot: BPF tethering offload off (iptables NAT path) |
| `72-netbpfload-kernel-gates` | all | boot: NetBpfLoad 5.4/5.10/5.15 kernel gates become log-only |
| `73-stock-kernel-flags` | all | boot: `OVERRIDE_ENABLE_UFFD_GC := false`, libui legacy gralloc, cpustatsd disabled (each only if the tree has it) |
| `74-ext4-share-dup-blocks` | baked | storage: `BOARD_EXT4_SHARE_DUP_BLOCKS` for microg/gms (not vanilla) |

Not covered: BPF programs that themselves need a newer kernel (netd/bpfloader may still fail to load them), the Rust zygote capability guard, and MindTheGapps APEXes that need EROFS. Check boot logs for those.
