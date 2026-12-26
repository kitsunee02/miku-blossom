# Project Clover Android 17 QPR2 (17-qpr2) — Redmi 9A (blossom) CI

> **Status:** parked
>
> | | |
> |---|---|
> | Releases | none |
> | Actions history | no build runs (counted 2026-12-26; wall-clock, failed and cancelled runs included) |
>
> Android 17 QPR2 base.
>
> Back to the [overview](../../tree/main).

Staged, resumable GitHub Actions build of Project Clover for the Redmi 9A (`blossom`). This branch is created from the ROM-neutral template on `main`.

| Part | Value |
|---|---|
| ROM manifest | `https://github.com/The-Clover-Project/manifest` branch `17-qpr2` (AOSP `android-17.0.0_r2`; on 2026-12-20 this manifest branch was still the bare AOSP manifest without Lineage/Clover snippets) |
| Lunch / target | `clover_blossom-cp2a-userdebug` / `clover` (`mka clover`) (from `buildflags.txt`) |
| Device sources | `manifests/17.0/device.xml` (device tree, sepolicy, hardware, kernel, vendor blobs) |
| Signing | your `android_vendor_lineage-priv_keys` -> `vendor/lineage-priv/keys` + `gen_keys.py`, keys kept as encrypted `signing-keys` artifact |

ROM identity (name, manifest, release prefix, keys) is in the **EDIT FOR YOUR ROM** block of `scripts/env.sh`.

Workflows: `build.yml` (staged build + release), `stage.yml` (one stage), `check.yml` (`m nothing`), `diag.yml` (disk usage). Run **Check ROM configuration** first, then **Build ROM**. CI-level fixes go on `main` and are merged into this branch.

## Source sync and storage

The default `SYNC_GROUPS=default,-kernel-platform` excludes Bliss manifest projects tagged `kernel-platform`. This device tree sets `TARGET_FORCE_PREBUILT_KERNEL := true` and packages a prebuilt kernel, so the separate Android GKI kernel-platform source trees are not used by this device build. Override `SYNC_GROUPS` only if you intentionally switch this device to building one of those kernel trees. The sync uses four concurrent Repo jobs, stores sync logs in the runner temp directory, and stops retrying immediately on `ENOSPC`.

The `15-bliss-product.sh` fixup adds `bliss_blossom.mk` and registers `bliss_blossom-cp2a-userdebug`. The original device tree only registers `lineage_blossom`, while Bliss `breakfast blossom` requests the Bliss-prefixed product; the fixup keeps the original Lineage product intact.

The runner creates the ROM workspace before installing the full Android host dependency set, reserves 5 GiB of host disk, and does not allocate a disk swapfile during Repo sync. A small disk swapfile is attempted only after source sync/pruning, and is skipped when it would consume the host reserve. This improves the standard hosted runner's peak source space, but is not a substitute for a larger runner if the selected Bliss manifest still exceeds the available disk. Google's current Android 17 AOSP setup guide lists 400 GB free disk (250 GB checkout + 150 GB build) and 64 GB RAM for a full AOSP workstation; this filtered Bliss device build is smaller, but the stock runner's roughly 145 GB disk / 15 GB RAM is still a hard resource ceiling, not a guaranteed full-build environment.

## Variants (vanilla / microg / gms)

**Build ROM** has a `variant` choice. `buildflags.txt` maps it to what the device tree would otherwise need:

| variant | exports | same as |
|---|---|---|
| `vanilla` | `BLISS_BUILD_VARIANT=vanilla` | `blissify blossom` |
| `microg` | `BLISS_BUILD_VARIANT=microg` | `blissify -m blossom` |
| `gms` | `BLISS_BUILD_VARIANT=gapps`, `WITH_GMS=true`, `GAPPS_ARCH=arm64` | `blissify -g blossom` |

`buildflags.txt` is read by `scripts/env.sh` before lunch and the build. `[all]` applies to every build (username, hostname, make target), `[vanilla]`/`[microg]`/`[gms]` are added on top, and a workflow input (`lunch_target`, `build_target`) always wins. Add any flag you want as `KEY=VALUE`. Releases, artifacts and Telegram captions carry the variant name.

Fixes in `patches/17.0/fixes/*.sh` have a `# scope:` line: `all` runs always, `nogms` is skipped for `gms` builds (`WITH_GMS=true` or `BLISS_BUILD_VARIANT=gapps`). A fix whose target code is missing in this Bliss version prints a warning and is skipped. `SKIP_FIXES="30 40"` skips fixes by number.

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

| `05-kernel-stock.sh.off` | off | (disabled for the release build, rename back to `.sh` to use) kernel: overlay the Xiaomi stock 4.19.127-perf kernel (branch `stock`) over the Nadeko one, also on resumed runs (manifest now points at `stock` too) |
| `76-bpf-less-kernel.sh.off` | off | (disabled with the stock kernel, rename back to `.sh` to use) boot: apply the BPF-less patch set from techyminati/fuck-bpf (`extras/bpf-less/`, best-effort, per-patch all-or-nothing) + netd no longer aborts when BPF init fails |
| `69-cromite` | nogms | browser: adds Cromite (prebuilt APK from LFS, ~309 MiB, replaces Jelly) into product; skipped for gms |
| `77-partition-reserve` | all | GApps room: reserve 600 MiB in product and 400 MiB in system (400 + 300 when Cromite is in the build) (RESERVE_PRODUCT_MIB / RESERVE_SYSTEM_MIB), checked against BOARD_MAIN_SIZE |

`scripts/partition-report.sh` runs in the collect step and prints every partition image's size, the total versus `BOARD_MAIN_SIZE`, and how much is left for GApps (also saved as `partition-report.txt` with the release files and in the job summary).

Not covered: BPF programs that themselves need a newer kernel (netd/bpfloader may still fail to load them), the Rust zygote capability guard, and MindTheGapps APEXes that need EROFS. Check boot logs for those.

## clover-17-qpr2 status
Scaffold taken from `bliss-17` (siso stop/resume, swap, partition report, SourceForge) with the Bliss-only fixes and patches removed and `12-clover-product-gen.sh` taken from `clover-16`. Device tree branch: `kitsunee02/android_device_xiaomi_blossom` `clover-17` (must exist). Never built yet: the `cp2a` release name and the Clover-specific fixes are untested. Kernel is Nadeko; the stock-kernel / BPF-less scripts stay disabled (`.sh.off`).
