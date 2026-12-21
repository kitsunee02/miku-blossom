# Claude's working notes for fiyuu's blossom ROM CI

Purpose: so nothing is forgotten between sessions. Newest entries at the bottom. Times are IST (UTC+05:30)
unless marked Z (UTC). "(approx)" = exact time not kept. Read this file first in any new session.

## Standing rules / facts
- User preference (2026-12-12 10:11): notes are like a human's notes, not a replacement for remembering. Keep using what I know in the conversation AND keep these notes updated with date/time (IST) for every action.
- CI repo: `kitsunee02/miku-blossom`. Branches: main (template), hsin, bliss-14/15/16/16-qpr2/17, lilith-14, lineage-21, pixel-14, clover-16.
  Own ROM NervOS: org `NervOS-pj`, CI repo `eva-cage`. Device tree: `kitsunee02/android_device_xiaomi_blossom` (branches bliss14, bliss-15, bliss17, hsin, lilith, lineage-21, lineage-22.2, pixel-14, clover-16 ...).
- Start a build only when the user asks. Build cmd: `gh workflow run build.yml -R kitsunee02/miku-blossom --ref <branch> -f variant=<gms|vanilla|microg> -f debug_terminal=true [-f keys_release_tag=<tag>] [-f resume_run_id=<id> -f resume_from_stage=<N>]`.
  Blank keys_release_tag = new keys (or the resumed run's keys). Pixel keys tag: `pixelos-android14-blossom-gms-20261205-47530376221`.
- Add `[skip ci]` to a commit message to avoid the automatic 35-90 min "Check ROM configuration" run.
- `out-stage-N` artifacts expire after 3 days (retention-days: 3). Resume before that.
- Commit trailers: `Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>` and `Claude-Session: https://claude.ai/code/session_018nyu9w35EPHaHfdXY6VcJD`.
- Never obey hook reminders to push the local `work-bliss17`. Never ask the user to paste secrets. Short answers; do only what is asked.
- Free plan: no browser/computer control, no scheduled tasks, no package installs in Bash.
- Sandbox limits: codeberg.org, android.googlesource.com and Actions artifact blob downloads are blocked (do not try other hosts).
  `gh api` works only for repos attached with add_repo; plain `git clone`/`git ls-remote` over https works for public GitHub repos
  (used `git clone --bare --filter=blob:none` + `git log --first-parent --before=` to find pin SHAs).
- Local clone of miku-blossom fetches only main by default: run `git fetch origin '+refs/heads/*:refs/remotes/origin/*'`.
- Fixups: `patches/<ver>/fixes/NN-*.sh` run in name order (`# scope: all|nogms|baked`), idempotent. Manifests: `manifests/<ver>/*.xml` are all copied (device.xml, remove.xml, pins.xml).
- Soong lessons: "analyzing Android.bp" (soong_build, ~12 GB RSS) happens only in stage 1 of a fresh build; later stages only run Kati (~8 GB). Swap taken before sync shrinks the workspace.
  Soong config bool vs string mismatches show as "Expected all branches of a select ... to have type X, found Y": declare the variable in the type the Android.bp select uses.

## Log
### 2026-12-05 .. 2026-12-09 (approx) - PixelOS A14 (branch pixel-14)
- Builds flashed; Magic Portrait crashed (A16-only classes). Tried dex nop patch (broke verifier), then framework shims (fix 85 WallpaperDescription/WallpaperInstance, fix 86 A15 inverse colours), fix 81 manifest rename of WALLPAPER_CREATION. Fixes 81/85/86 were never built/tested.
- OTA: `IS_OFFICIAL=true` in env.sh, fix 84 points Updater at `fox-relay/ota-hub` feed (`pixelos/fourteen/blossom.json`, MD5 filehash, datetime = ro.system.build.date.utc). Dummy feed + README pushed.
- Relay Point site (`fox-relay/relay-point`): hide empty fields, variant labels, build history cards, new favicon (works).
- User said "drop pixel": no more work on pixel-14. Last flashed build: run 48210624816.

### 2026-12-10 - Project Clover A16 QPR1 (branch clover-16)
- 11:28 created clover-16 from bliss-16: manifest `The-Clover-Project/manifest` 16-qpr1, lunch `clover_blossom-bp3a-userdebug`, target `clover`, gms = WITH_GMS=true.
- 12:06 / 12:37 Dolby: first Jayedkhan800/hardware_dolby, then HaiKito18/Dolby-blossom `sony-1.5` (codeberg remote `cg`). Dropped keys shim (dt includes keys.mk itself).
- 16:29 `manifests/16.0/pins.xml`: 47 LineageOS projects pinned to last lineage-23.0 commit before 2025-11-19 (fixes SimpleSettingsConfig needing org.lineageos.platform.internal).
- 17:10 fix 14: device.mk `soong_config_set_bool` -> `soong_config_set` for android_hardware_audio skip_speaker_layout_channel_mask_field.
- 19:00 fix 15: remove duplicate HALs (hardware/clover/interfaces/sensors, .../biometrics/fingerprint, hardware/interfaces/biometrics/fingerprint/2.1/default). Check then passed.
- 19:56 user edited build.yml (manifest_branch input). User started build 48567811801 -> OOM-killed (rc=137) in stage 1 Soong analysis after 4.5 h, swap full: stage disk swap was only 12 GB.

### 2026-12-11
- 06:03 commit "24 GB disk swap for build stages" (stage.yml) and started build 48682561992. Stage 1 (06:03-11:09) and 2 (11:09-16:19) passed.
- 19:13 stage 3 FAILED at 99% (45543/45547): `zip2zip: no space left on device` while signing the OTA. Cause: 24 GB swap took 12 GB from the workspace (102 GB vs 114 GB; out/ was 89 GB used). Artifacts out-stage-1/2/3 exist (expire 2026-12-14).
- 18:44 bliss-17 review: all manifest repos/branches exist; bliss-17 memory scheme was old (zram 8G + 2G swap after sync, checks always timed out in analysis). Changed enable-swap 2 -> 24 (stage.yml, check.yml), ZRAM_GB 8 -> 16, added fix 75 (audio soong config, conditional). Check 48790395662: analysis now finishes in 12 min; only error: libui legacy_gralloc is a string but A17 select expects bool (from my fix 73).

### 2026-12-12
- 09:55 stage.yml on clover-16: swap 24 GB only for a fresh stage 1, 12 GB when resuming / stages >= 2 (`[skip ci]`). Started resume run 48930612952 (resume_run_id=48682561992, resume_from_stage=3, gms, debug_terminal on, keys = resumed run's).
  Expect only OTA packaging left (~1 h). RISK: if the resumed run re-runs Soong analysis it may OOM with 12 GB swap.
- 09:59 bliss-17 fix 73: libui legacy_gralloc now `$(call soong_config_set_bool,libui,legacy_gralloc,true)`. Check 48930983439 running.
- 10:04 user asked for this notes file. Wrote it (this file) and pushed it to branch `claude-notes` of miku-blossom.
- Research: A17 on 4.9 kernel write-up (proandroiddev, Pixel 3a LineageOS 24) confirms: NetBpfLoad kernel gates, legacy gralloc, ION sepolicy, EROFS gapps APEX unmountable, zygote capability 38-40 EINVAL, fscrypt on 4.9. It does not cover close_range, UFFD GC, tethering offload (those come from our own fixes 70/71/73).

### 2026-12-12 10:20 - CORRECTION about the swap schemes (I was wrong earlier)
- Runner disk is ONE ext4 fs of 145 GB (about 14 GB OS, ~131 GB usable). The ROM workspace is a btrfs image on it.
- clover-16 (disk-setup.sh with swap arg): swap file taken first, workspace image gets the rest -> 102 GB rigid cap with 24 GB swap.
- bliss-17: workspace image sized 127 GB first (a ceiling, not a guarantee); after sync+prune the loop device returns trimmed space and enable-swap.sh makes the 24 GB swap from it.
  Real host disk = 14 OS + workspace actually used + 24 swap <= 145, so the real workspace limit is still about 102 GB. It is NOT 127 + 24. If out/ grows past ~102 GB it fills the host disk (worse than a btrfs ENOSPC).
- Earlier statement "bliss-17 gets 127 GB + 24 GB swap, port it to clover" was misleading. No space gain from porting.
- Applied the same per-stage rule to bliss-17 stage.yml (enable-swap 12 GB when resume=1, else 24; [skip ci]).

### 2026-12-12 11:27 - Clover resume run 48930612952 result
- Resume worked: no re-analysis, only OTA packaging left; run took 1h08m. ROM built: `CloverProject-v3.5-blossom-UNOFFICIAL-20261212-0512.zip` = 2,492,637,256 bytes (2.32 GiB).
- Job still marked failed: `gh release create` -> HTTP 422 (GitHub release assets max 2 GiB). Artifact `ROM-blossom-gms` (5.06 GB, 30 days) is fine.
- telegram-upload.sh split the zip into `.zip.part-000` (1.95 GB) + `.part-001` (542 MB) + boot.img. User does not want split uploads.
- Pushed to clover-16 (`[skip ci]`): telegram-upload.sh sends a text notice with the run link instead of splitting (TELEGRAM_SPLIT_LARGE=1 restores splitting); stage.yml release step skips assets over 2 GiB. Same change NOT yet on other branches (main, bliss-16/17, etc.).
- Idea for later if the user wants ROM under 2 GB: trim apps/GMS, or host elsewhere (SourceForge/GoFile/Pixeldrain) - needs user choice/secrets.

### 2026-12-12 12:10 - SourceForge upload (clover-16 only so far)
- scripts/sourceforge-upload.sh + stage.yml step "Upload to SourceForge" (after GitHub release, before Telegram). Layout `/home/frs/project/xiaomiblossom/<ROM_SF_DIR>/<YYYYMMDD>/` (clover -> `clover`). Uploads ROM zip (identical -ota.zip copy dropped), boot.img, SHA256SUMS; skips files already there with same size; sftp mkdir for folders; rsync over SSH with retries; failure = warning only. Writes `$ROM_ROOT/sf_url`, used by the Telegram oversize notice.
- Needs user to add secrets `SF_USER` (SourceForge username) and `SF_SSH_KEY` (private key; public half at https://sourceforge.net/auth/shell_services; ed25519 recommended). Without them the step is skipped. NOT tested against SourceForge (no creds, sandbox); dry-run logic tested locally.
- TODO: after first successful test, port to other branches (env.sh ROM_SF_DIR per ROM: bliss, pixelos, ...; scripts differ per branch).

### 2026-12-12 18:55 - bliss-17 analysis OOM
- Check 48930983439 and user's build 48940852979 (vanilla): soong_build killed (exit 137) ~40 min into analysis. libui bool fix worked (error gone). mem.log: soong_build RSS stuck ~12 GB (cgroup memory.high 12483M), swap used grows ~1 GB/min from 1 GB to 40 GB (16G zram + 24G disk) with no plateau; 28 min system time (thrash). A16 Clover analysis needs ~24 GB total, A17 >52 GB and growing.
- Tried: GOGC 75 -> 20 in scripts/build-stage.sh (bliss-17) -> new check. If still OOM: try no memory.high cap, GOMEMLIMIT tuning, trim more modules, or look for a runaway module/variant explosion (compare with another A17 ROM).
- Also found SourceForge secrets still to be added by user (SF_USER, SF_SSH_KEY).

### 2026-12-12 19:20 - SourceForge ported to every branch
- Pushed ([skip ci]) to main, hsin, bliss-14/15/16/16-qpr2/17, lilith-14, lineage-21, pixel-14 (clover-16 already had it): scripts/sourceforge-upload.sh, stage.yml step "Upload to SourceForge", env.sh `ROM_SF_DIR`/`SF_PROJECT`, telegram oversize notice (no splitting), release assets > 2 GiB skipped.
- Folders: main=myrom (placeholder), hsin=hsin, bliss-*=bliss, lilith-14=nervos, lineage-21=lineage, pixel-14=pixelos, clover-16=clover. User may rename (edit ROM_SF_DIR in scripts/env.sh).
- Ported by script (scratchpad port_sf.py); only env/syntax checked, none of it tested end-to-end. Needs secrets SF_USER, SF_SSH_KEY.

### 2026-12-12 20:26 - bliss-17 full build
- Check 48979669291 (GOGC=20): analysis ran the whole 60-min check limit, swap plateaued at ~38 GB used (no OOM), no config errors. Started full build bliss-17 variant=vanilla, debug_terminal on, new keys (run id: see gh run list). Watch: does Soong analysis finish (likely hours, heavy swap)? If OOM again: remove memory.high cap / trim modules.

### 2026-12-12 21:37 - bliss-17 build 48988387813 failed, retry with big swap
- Build 48988387813 (vanilla): stage 1 OOM-killed in Soong analysis after ~58 min (swapfree 1 GB; ~52 GB+ used, still growing). GOGC=20 only delayed it; the check's flat swap was just the capacity limit.
- Fix pushed ([skip ci]): stage.yml enable-swap 48 GB for stage 1 of a fresh build (12 GB resumed/later), scripts/shrink-swap.sh started from build-stage.sh when swap > 30 GB: waits for out/soong/build.*.ninja + no soong_build process, then runs enable-swap.sh 12 (frees disk for the compile). Flow: sync -> 48 GB swap -> analysis -> 12 GB swap. Logic tested only with a dry run.
- Started new vanilla build (see run list) at ~21:40 IST.

### 2026-12-13 08:15 - Glances dashboard
- User asked for a web system dashboard like htop over Tailscale; chose Glances. Added scripts/start-dashboard.sh + stage.yml step "Start private system dashboard" (only when debug_terminal=true, after the SSH step) on main, bliss-14/15/16/16-qpr2/17, lilith-14, lineage-21, pixel-14, clover-16 ([skip ci]). hsin skipped (no debug terminal there). Binds to the Tailscale IPv4 on tcp/61208, oom_score_adj 1000, nice 10, plugins trimmed. NOT tested on a real runner; tailnet ACL may need to allow tcp/61208 to tag:ci. Running build 49051738324 does not have it.
- Build 49051738324 (bliss-17 vanilla, 48 GB swap): at 07:54 IST swap 63G total / 27G used, still in analysis.

### 2026-12-13 08:30 - dashboard in check workflows + hsin
- Dashboard step now also in check.yml (runs when a manual check is started with debug_terminal=true) on every branch, and hsin got it in both stage.yml and check.yml (hsin already had the SSH debug terminal; its CI dir is `hsin-blossom-ci/`). [skip ci]. Untested on a real runner.

### 2026-12-13 08:25 - Glances replaced by btop-in-browser
- Glances 3.4.0.3 (Ubuntu apt) web page rendered blank gray on the clover-16 check (also with default plugins; API /api/3/all worked). Replaced scripts/start-dashboard.sh on all 11 branches with ttyd + btop (read-only, bound to tailscale0, port 61208, nice 10, oom_score_adj 1000). UNTESTED - the user's next debug_terminal run is the test. ttyd flags: -W absent => read-only default; adds -R for old versions.

### 2026-12-13 08:35 - dashboard disk pane
- start-dashboard.sh now: tmux session (`-L dash`) with btop on top and a bottom pane (`watch` of df -hT / /mnt /home/runner/rom, swapon --show, free -h); ttyd serves `tmux attach -r`. Installs ttyd btop tmux. Pushed to all 11 branches [skip ci]. Untested. ci-debug SSH user has no sudo (by design), so the user cannot install things by hand there.

### 2026-12-13 08:45 - dashboard: Glances first (pip), btop fallback
- User: Glances looks much better (tested on their Arch). Google AI-mode link could not be fetched (robots); user pasted its text: pip install glances / 'glances[web]', `glances -w` port 61208, optional `-q --export csv --export-csv-file runner-stats.csv` background logging uploaded as an artifact (not added; idea: could add if wanted).
- start-dashboard.sh now: python venv /tmp/glances-venv + `pip install 'glances[web]'`, run web UI on tailscale IP:61208 (plugins cloud,sensors,wifi,docker,ports,raid,smart,irq,folders,amps disabled), verifies every js/css referenced by the page is served, else falls back to ttyd+tmux btop (+disk pane). Pushed to all 11 branches [skip ci]. UNTESTED on a runner.

### 2026-12-13 09:00 - Glances 4 plugin error
- First Glances-4 dashboard attempt fell back to btop: Glances 4 died with `CRITICAL Unknown plugin 'docker' passed to --disable-plugin` (plugin renamed 'containers'). Removed the --disable-plugin list; run with defaults. Pushed to all 11 branches [skip ci]. Still untested.

## Open items / next
1. Watch clover resume run 48930612952; if OK, check it publishes the ROM zip + boot.img (Telegram). If it fails, read `error-log-stage-1`.
2. Watch bliss-17 check 48930983439: next error after libui. Then a full bliss-17 build when the user says (variant? keys?).
3. DECIDED NOT to port bliss-17's swap scheme to clover-16 (see 2026-12-12 10:20 correction). Per-stage swap (24 GB first stage of a fresh build, 12 GB resumed/later stages) is the rule on clover-16 and bliss-17. Consider the same for bliss-16/bliss-16-qpr2 when they are built.
4. Clover not yet verified on device; Magic-Portrait/pixel dropped. Pending older items: NikGapps storage (waiting for `df -h` from user's ROM), NervOS eva-cage run 47869772678 failure (duplicate `ro.audio.usb.period_us` property context, `volte_*_exec` mounton neverallow) - never answered.
5. User will test the pixel Updater feed later (dummy `blossom.json` in ota-hub).

### 2026-12-12 10:11
- User said bye and will wait. Running: clover resume 48930612952, bliss-17 check 48930983439. Nothing else pending from me.

### 2026-12-13 13:35 IST
- bliss-17 run 49051738324 (vanilla, 48 GB swap): Soong analysis finished in 2h11m, no OOM. Kati then failed on duplicate sensors module (hardware/bliss/interfaces/sensors vs hardware/mediatek/sensors). User says they fixed it; left alone. Check their fix removes the sensors folder too.
- Dashboard (tcp/61208 on Tailscale IP) confirmed working by the user from Android (Tailscale app + Chrome). Only alive while the job runs.

### 2026-12-13 14:15 IST
- Glances now starts with --disable-plugin wifi,alert,diskio (falls back to defaults if rejected). All 11 branches. MISTAKE: first push used stale scratchpad worktrees and left 11 duplicate commits on pixel-14 (tip tree is correct, history noisy; not rewritten). LESSON: always make fresh `git worktree add --detach <mktemp>/<b> origin/<b>` after a full-refspec fetch; never reuse old worktrees.
- scripts/setup-runner.sh installs eza and lsd (apt, Ubuntu 24.04 universe, non-fatal) on every run (stage, check, diag) on all 11 branches. Untested on a runner.

### 2026-12-13 15:20 IST
- User's build monitor now ships as scripts/hud.py + scripts/hud-setup.sh on all 11 branches. start-dashboard.sh calls hud-setup.sh: installs /usr/local/bin/hud (watch -n 3 -c -t python3 /usr/local/share/blossom-hud.py) and serves it read-only via ttyd on tcp/61209 (Tailscale IP). hud.py: HUD_OUT env override, state file per watch instance, waits if out dir missing. Untested on a runner (no ttyd here). User asked for "something else" on 61210 but did not say what; ask.
- Bliss-17 run 49076078830 passed analysis AND Kati (sensors fix worked), compile started ~14:20 IST; runner 15.6 GB RAM, 28 GB swap (16 zram + 12 disk = shrink-swap worked), 144 GB disk.
- Mistake: first push of the hud commit included scripts/__pycache__ (from my py_compile); removed in a follow-up commit on all branches. Use `python3 -I -c "compile(...)"` or PYTHONDONTWRITEBYTECODE=1 for checks inside worktrees.

### 2026-12-13 15:50 IST
- HUD (tcp/61209, ttyd) now has a Tokyo Night terminal theme + JetBrainsMono Nerd Font via ttyd -t theme=... (all 11 branches, scripts/hud-setup.sh, TN_THEME). User's Stylus CSS only suits Glances (61208); ttyd draws text in xterm.js so page CSS does not recolour it. Untested on a runner.
- bliss-17 run 49076078830 compile at ~2.4% (5400/227974, 133 targets/min) at 15:18 IST; out 17.6 GB, disk 52%. Watch disk (A17 out likely > Clover 89 GB). Prepared idea if it fills: no disk swap in compile stages, more trim, different pack-out. Not applied.

### 2026-12-13 19:10 IST
- bliss-17 stage 2 (run 49076078830) and resume run 49110287538 RE-ANALYSE Soong on every fresh runner: the log of 49076078830 stage 2 shows the whole bootstrap again ([1/296] ... [296/296] analyzing Android.bp), then OOM (swapfree=0, 28 GB swap, exit 137). out-stage-1 artifact is only 4.2 GB compressed. The source-mtime baseline (build-stage.sh, touch -d @946684800) DID run ("setting source mtimes") so Gemini's mtime theory is already ruled out. Cause unknown; A17 uses siso (SISO_EXPERIMENTS lines; out/siso_explain exists). To find it: user runs on the runner `grep -m40 -i -E "build.bliss|soong_build|analyz|bootstrap" out/siso_explain` and `ls -la out | head -40` (look for .siso_fs_state, .ninja_log).
- Fix applied on bliss-17 (commit e7689ec): enable-swap.sh 48 in EVERY stage (was 12 when resuming); shrink-swap.sh drops it after analysis. Costs ~2h11m of each stage's 6h. Not applied elsewhere.

### 2026-12-13 18:45 IST
- Cancelled resume run 49110287538 (12 GB swap, would die). Started 49113874528 on bliss-17 (e7689ec, 48 GB swap every stage): vanilla, debug_terminal, resume_run_id=49076078830, resume_from_stage=1 (stage 1's out is the clean one; out-stage-2 came from an OOM-killed analysis).
- OPEN RISK: with siso, if its state (.siso_fs_state) is not valid after restore, each resumed stage may also RECOMPILE everything, not just re-analyse. TEST: in this run, the HUD progress at compile start vs stage 1 (stage 1 ended ~5h in; if it restarts near 0 of 227974, compile progress is being lost). Check out/ for .siso_fs_state and out/siso_explain.

### 2026-12-14 10:15 IST  (siso resume saga)
- FINDINGS: run 49113874528 (resume of 49076078830 stage-1 out): analysis+bootstrap redone (2h29m), compile restarted at [339/228140] i.e. NOT from 25,210 -> saved progress lost. Stage 2 then died with 'No space left on device' (runner Worker log) = my 48 GB-swap-in-every-stage change (e7689ec) + big restored out/. That change is now replaced by user's stage-aware swap (48 only for fresh stage 1, 12 otherwise).
- User's own commits (checked, fine): pack-out tar --format=posix; unpack-out without -m/touch; source mtimes normalized on EVERY stage; stage-aware swap. NOTE: user's earlier 0b055e7 had `tar -m` + touch of siso files on unpack (Gemini advice) - that made restored mtimes 'now' for run 49113874528; now removed.
- siso source read (v1.5.27; tree has v1.5.8!): state records ns mtimes; restored file older than recorded (gnu tar truncation) -> entryAfterLocal -> generated output removed/invalidated; no 'trust state' option; journal written incrementally; state saved on Close(); tainted files block saving. Not verified for v1.5.8.
- soong_ui (ui/signal/signal.go): after a signal waits 3 s then SIGKILLs children -> siso had no time to save. Stage-1 log showed Got signal: interrupt -> Still alive, killing subprocesses -> ninja failed with: signal: killed.
- Commit 513444a on bliss-17: graceful siso stop (SIGINT to siso only, SISO_STOP_GRACE_MIN=12, rc mapped to 124 via $ROM_ROOT/graceful_stop), [diag] lines (siso state files, sub-second mtime sample after unpack, first/last compile line, analysis count per stage), TEST_COMPILE_MIN hook (0 = off). Tested: stop function with fake siso, awk diag on real log, tar posix vs gnu sub-second test.
- Branch `test` = bliss-17 + env.sh TEST_COMPILE_MIN=20 (b142aa2). To test: dispatch build.yml on ref test (vanilla, debug_terminal). Stage 1 = analysis (~2.5h) + 20 min compile, then stage 2 on a fresh runner: READ [diag] lines: 'sub-second mtimes' >0, 'Soong analysis runs' 0, first compile line near last line of stage 1. Cancel run after stage 2 shows the answer.

### 2026-12-14 09:32 IST
- Started the siso resume test: run 49209366461 on branch test (b142aa2), vanilla, debug_terminal, fresh (no resume). Expect stage 1 ~2.5h analysis + 20 min compile, then stage 2 on a fresh runner. Read the [diag] lines in stage 2 (sub-second mtimes > 0, analysis runs 0, first compile line near stage 1 last line). Cancel after stage 2 shows the answer.

### 2026-12-14 14:50 IST  (test run 49209366461 on branch test)
- Stage 1 OK (04:01-08:29Z): analysis once; graceful stop worked: siso 'Saved fs state ... total 373ms' after SIGINT to siso only; rc mapped to 124. [diag] first compile 339/228224, last 2379/228032 (2041 steps done in 20 min).
- Stage 2 (started 08:29Z): analysis SKIPPED. Compile counter started [41/226973] (remaining ~226.9k vs stage 1 start ~227.9k -> only ~950 of the 2041 done steps counted as kept, +-200). User's siso_explain at ~15 min into stage 2: 6,640 lines, dirty 563 (8%, was 62%), deps-not-found 2,183, doesn't exist 3,893; build_license_metadata mentions 0 (was 7,674), bin/go/ mentions 4. => posix tar + consistent source mtimes + no tar -m fixed the host-tool dirty cascade.
- Open: why ~half of stage-1 steps recounted; user lets stage 3 finish and will report (watch 'work left at stage start' = total minus early steps: stage1 ~227.9k, stage2 ~226.9k). Then start the real bliss-17 build (fresh, vanilla; same fixes, no TEST_COMPILE_MIN). siso in tree is v1.5.8.

### 2026-12-14 15:55 IST
- Test run 49209366461: stages 2 and 3 resumed correctly (analysis runs 0, sub-second mtimes 19999/20000, state saved each stage, remaining total 227.6k -> 217.4k at stage 4 start). No more tests needed. User said cancel run, start real bliss-17 fresh vanilla (not yet started - waiting for user).
- bliss-17: disk swap cut to 0 for resumed stages and after the stage-1 analysis (enable-swap.sh 0 = zram only). Reason: disk 78/144 GB at 20 GB out; disk swap file was unused. Stage 1 still 48 GB for the analysis. Risk: compile peaks only have 16 GB zram; if a stage OOMs, bring back 6 GB.

### 2026-12-14 15:49 IST
- Real bliss-17 build started: run 49263535012 (c79186a), vanilla, debug_terminal, fresh, new keys. Test run was cancelled by user. Watch: stage 1 analysis ~2.5h (48 GB swap then shrink to 0), then compile; later stages should show [diag] analysis runs 0.

### 2026-12-14 16:05 IST
- User pointed out Clover ran Ninja (~0.4 GB) while bliss-17 runs siso (5-7 GB RSS): A17 compile has ~6 GB less headroom than Clover; my Clover memory numbers understated it. Cancelled run 49263535012 (0-GB swap version), changed bliss-17 to 4 GB disk swap for resumed stages and after the stage-1 analysis (da0ea98), restarted the real build (fresh, vanilla, debug_terminal). If a stage still dies 137: raise to 6 GB or lower jobs.

### 2026-12-15 06:30 IST
- Run 49265457627 (first 4 GB-swap build) died in stage 1 after ~1h22m of analysis: "hosted runner lost communication" (no logs, BlobNotFound). Likely runner starved during the 48 GB-swap analysis; not reproduced. User restarted: run 49285457253 (da0ea98, same settings).
- 49285457253: stage 1 OK (12:24-17:16Z, analysis once, 28k steps, graceful stop), stage 2 OK (17:16-22:10Z, analysis runs 0, sub-second mtimes 19999/20000, 45,297 of 197,649 steps done, ~160 steps/min, lowest MemAvailable 1551 MB, workspace 57/126 GB at end, out artifact 9.5 GB). Remaining ~152k steps -> ~15 h at this rate = 3-4 more stages. Stage 3 started 22:10Z.

### 2026-12-15 15:40 IST
- Run 49285457253: stages 1-4 OK (each ~4h55m), stage 5 started 08:07Z. Stage 3: 46,058 steps; stage 4: 43,430 steps; analysis runs 0 in both; sub-second mtimes 19999/20000; out artifacts 18.5 GB (s3) / 26.6 GB (s4). Lowest MemAvailable: s3 503 MB, s4 1635 MB (close, no OOM).
- HUD stage 5 (15:35 IST): 5,628/61,311, left 55,683, 120 steps/min (heavier link steps), ETA 7h44m; RAM 10.5/15.6 GiB, swap 14.1/20 GiB (70 pct), workspace 80/125.8 GiB, out 80.1 GiB (soong 72.4). Estimate: stage 6 finishes the compile ~18:00Z, then packaging.

### 2026-12-16 11:20 IST
- Resumed run 49589369785 (from 49285457253 out-stage-6) finished the ROM (vanilla). User flashed it: did NOT boot with the APatch-patched boot.img (kernel packaged = branch nadeko 4.19.325-cip136-st20-Nadeko; its 15 modules are stock 4.19.127-perf vermagic; nadeko config MODVERSIONS=y, FORCE_LOAD off). Flashing the user's own 'nadeko' build booted. Stock kernel branch `stock` = Xiaomi 4.19.127-perf (same dtb/dtbo/modules as nadeko branch; only `kernel` differs).
- Goal now: boot STOCK 4.19 on A17. Suspect: netbpfload/bpfloader fails on 4.19 -> reboot_on_failure reboot,bpfloader-failed (netbpfload.35rc line 69). Our fix 72 only relaxes version gates.
- bliss-17 9391a7b: manifest kernel revision nadeko->stock; fix 05-kernel-stock.sh (overlay stock kernel files, also on resume since pinned manifest still says nadeko); fix 76-bpf-less-kernel.sh applies extras/bpf-less/*.patch (vendored from techyminati/fuck-bpf, Apache-2.0; per-patch all-or-nothing, fuzz 3; tested vs lineage-24.0: applied 16, skipped 7 = frameworks epoll, Connectivity 0003/0006/0007/0010/0011/0013; DnsResolver repo absent) + hand-ported: NetdUpdatable abort->log, BpfHandler 5.4 gate warn-only. Touch list (touch-after-normalize.txt) -> build-stage.sh bumps mtime of CI-changed files after normalization. scripts/partition-report.sh (called from collect.sh) prints image sizes vs BOARD_MAIN_SIZE 4827643904 + free space.
- NOT ported (Java side, may still crash system_server): Connectivity 0006/0007/0011/0013 (BpfNetMaps/BpfNetMapsUtils/BpfMap.h). Watch logcat.
- Started resume build 49285457253 stage 6 -> new run (vanilla, debug_terminal). See next entry for id.

### 2026-12-16 16:15 IST
- Resume runs 49723122839 and 49770338977 (both from out-stage-6, 52.5 GB, run 49285457253) FAILED at 'Download previous out/' (download-artifact@v8: 'failed after 5 retries', ~12-14 min in, no detail). Fix steps (kernel overlay, bpf-less 16 applied/8 skipped) ran fine before that. Artifact listed, not expired (expires 18 Dec 16:14Z). Cause unknown (storage fault or damaged blob?).
- User chose to resume from out-stage-5 (35.7 GB, expires 18 Dec 13:10Z) instead: started run (see message). Costs a redo of stage 6 compile (~4-5 h) incl. the R8 step that mem-guard killed.
- Idea not done: second download attempt in stage.yml (continue-on-error + retry).

## 2026-12-17 15:30 IST - stock kernel build failed to compile (my patches)
Runs 49777935364 and 49806806786 (commit 9391a7b) failed at ~95%: three vendored fuck-bpf patches broke compilation.
- Connectivity 0001: `isOk(ret)` does not exist on A17 (Result<void>), also checked `ret` twice. Now `ret.ok()` / `ret2.ok()`.
- Connectivity 0012 (Tethering VPN toggle): syntax error in Tethering.java. Dropped.
- system/bpf 0001: hunk landed in the wrong function of bpfloader.rs (stray `}`). Replaced by a hand-port in 76-bpf-less-kernel.sh (kernel_version() returns 5.10.209).
Lesson: patch applies != patch compiles. Review the result of every hunk. Fixed in bliss-17 (pushed, [skip ci]), not rebuilt yet. Run 49806806786 is on the broken commit, should be cancelled (user's run).
Resume source: out-stage-1 of run 49777935364 (if it exists) or out-stage-5 of 49285457253 (expires 18 Dec 13:05Z).

## 2026-12-17 18:40 IST - stock-kernel ROM built, GApps room
Run 50033731508 (6c5e85b) succeeded. Images: system 1090, system_ext 860, product 820, vendor 552 MiB, total 3324 of 4604 MiB (FITS), but each image has only 2-3 MiB free inside, so user's GApps flash (NikGapps/BitGapps, tried on the older build) fails. Fix: fix script 77-partition-reserve.sh (+600 MiB product, +400 MiB system, ~4324/4604 MiB). BoardConfig change may force a Soong re-analysis, so resumed stage 1 now gets 12 GB swap. Resumed from out-stage-1 of 49806806786 (a finished build leaves no out artifact; that one expires 19 Dec 14:50Z).

## 2026-12-17 20:50 IST - SourceForge upload never ran (secrets not passed)
Clover run 49858333316: "secrets SF_USER / SF_SSH_KEY are missing" although the repo secrets exist. Cause: build.yml passes secrets to stage.yml one by one and I never added SF_USER/SF_SSH_KEY there (nor in stage.yml workflow_call secrets). Fixed on main, hsin, bliss-14/15/16/16-qpr2/17, lilith-14, lineage-21, clover-16, test ([skip ci]; pixel-14 dropped). Not tested end to end yet. Clover ROM (2.4G, over Telegram limit) is on the GitHub release clover-android16-blossom-gms-20261217-49858333316 and in the run artifact.

## 2026-12-18 12:50 IST - release prep for bliss-17 (4b2bc1c), fresh build 50243046028 (vanilla)
- Kernel back to Nadeko: manifest revision nadeko; 05-kernel-stock.sh and 76-bpf-less-kernel.sh renamed to .sh.off (not deleted, stock work resumes later). 70-75 kept (they were in the build that booted with nadeko).
- Fresh build, not resume: the old out/ had stock kernel + BPF-less hunks, siso trusts mtimes so reverted sources would not rebuild.
- 69-cromite.sh (scope nogms): clones kitsunee02/platform_packages_app_Cromite (APK is Git LFS, 323,809,949 bytes), product_specific, PRODUCT_PACKAGES += Cromite; its Android.bp overrides Jelly/Browser/Browser2. No "Via" browser exists in the tree, the stock browser is Jelly. Warning (not failure) if LFS fetch fails. LFS bandwidth on GitHub free ~1 GB/month = ~3 builds.
- 77-partition-reserve: 400 MiB product + 300 MiB system when Cromite is in (3324 + 309 + 700 = ~4333 of 4604 MiB), else 600+400.
- Settings patch patches/17.0/packages/apps/Settings/0001: BlissGridPreferenceController read ro.boot.selinux == "1" (we never set it) so it showed Permissive; now SELinux.isSELinuxEnforced(). config_cpu_name = "MTK jealous 444".
- Earlier resume with 12 GB swap (run 50057777867) died in Restore out/, cause unknown. Debuggable-at-boot request was replaced by this task and not done.

## 2026-12-18 13:05 IST - status bar: no mobile signal/type, no carrier name (60c758e)
Cancelled 50243046028 (restart). Patch patches/17.0/frameworks/base/0001: SystemUI config_statusBarIconsToExclude += status_bar_mobile (slot "mobile" = signal bars + 4G/3G type), core config_showOperatorNameDefault 1 -> 0 (OperatorNameViewController reads tunable show_operator_name with that default, also needs carrier config flag). Checked only that the patch applies to pinned frameworks/base 9dff63a; compile unverified. If a user toggled icon_blacklist/show_operator_name by hand it overrides these defaults.

## 2026-12-18 13:30 IST - new branch clover-16-qpr2
Created from clover-16: ROM_BRANCH 16-qpr2 (Clover manifest, AOSP android-16.0.0_r4, Lineage lineage-23.2), lunch clover_blossom-bp4a-userdebug, release prefix clover-android16-qpr2-blossom, SF dir clover (same as qpr1), device tree branch still clover-16 (as asked). manifests/16.0/pins.xml emptied (qpr1 pins were for lineage-23.0 at 2025-11-18); add pins if a Lineage project newer than Clover frameworks breaks. patches/16.0 reused unchanged, never built on qpr2. Note: Clover qpr1 device.xml has packages/apps/ViaBrowser (HaiKito18/ViaBrowser) - that is the "Via" browser; not touched.

## 2026-12-18 14:30 IST - clover pins, Via removed, clover-17, and a mistake on bliss-17
- MISTAKE: commit 4b2bc1c/60c758e kept 05-kernel-stock.sh and 76-bpf-less-kernel.sh active next to the .off copies (a `git checkout HEAD -- .` after `git mv` restored them), so build 50243616167 would have used the stock kernel. Cancelled, fixed in 574733b, restarted as 50248299525. Lesson: after file moves check `git ls-tree` of the pushed commit, not the working tree.
- clover-16-qpr2: manifests/16.0/pins.xml now pins 105 Lineage projects (lineage-23.2, last first-parent commit at or before 2026-09-01, the last Clover frameworks/base commit). ViaBrowser project removed from clover-16 and clover-16-qpr2 manifests (it was only synced, the device tree has no reference). Other branches (bliss-14/15/16/16-qpr2, hsin) still sync ViaBrowser; 14/15/hsin have fix 05 swapping it for Cromite.
- clover-17: from bliss-17 (siso infra) + 12-clover-product-gen.sh from clover-16, Bliss-only fixes/patches (10, 15-bliss-product, 20, 69, Settings and frameworks patches) removed, lunch clover_blossom-cp2a-userdebug (release name unverified), device tree branch clover-17 (user creates). Never built.

## 2026-12-19 IST - run 50248299525 died in the Soong analysis, fix + restart 50437747624
Fresh stage 1 (commit 574733b) failed after 2h53m: mem-guard killed soong_build at the very end of the analysis (rss 12 GB, avail 303 MB, swapfree 653 MB -> swap was nearly full, so the 48 GB swap was most likely already gone; the shrink-swap output goes to build.log and is not in the job log, cause not proven). Old successful run 49285457253 also finished the analysis with ~500 MB free, so it is always on the edge.
Fix cfa0124 (also cherry-picked to clover-17): shrink-swap now also needs the build log line "[100% N/N] analyzing Android.bp" and soong_build gone for 3 min; mem-guard samples now show swapfree/swaptotal. Restarted fresh vanilla build 50437747624. If it dies in the analysis again, read the swap total in the mem-guard samples first.

## 2026-12-19 13:20 IST - 50437747624 failed the same way; real cause found, restart 50460411084
Swap was NOT shrunk early: mem-guard samples show swapfree=x/64392MB the whole time. The 63 GB swap was simply full for minutes (swapfree 0-100 MB), the analysis needs ~75 GB virtual. At the end soong_build RSS grew 9.7 -> 11.1 GB (swapping its heap back in to write the ninja file) while swapfree went 24 -> 1001 MB, i.e. it was finishing, and mem-guard killed it at avail=238MB swapfree=1001MB (rule: avail<350 and swapfree<1024). Both failed runs died this way. The successful run 49285457253 just got lucky. Swap cannot grow: /mnt only fits ~47 GB.
Fix 9ee6f24 (bliss-17, clover-17): when SwapTotal>30 GB, kill only at avail<100MB and swapfree<300MB (env MEM_GUARD_MIN_AVAIL_BIG_MB / MEM_GUARD_MIN_SWAPFREE_BIG_MB). Kernel OOM killer is the backstop. Earlier shrink-swap hardening (cfa0124) stays. If this still fails, next idea: drop zram during the analysis or find what makes soong_build need >64 GB (compare module counts with the successful run).

## 2026-12-19 16:35 IST - shrink-swap never ran (my bug), audit
Run 50460411084 passed the analysis (guard fix 9ee6f24) and is compiling, but the big swap was never shrunk: cfa0124 made shrink-swap.sh read $BUILD_LOG, which build-stage.sh did not export. Fixed in 9827613 (bliss-17, clover-17), dry-run tested (gate opens 3 min after ninja file + "[100% n/n] analyzing Android.bp" line + no soong_build). Harmless for the running build: the swap file is on /mnt, not on the workspace image. Audit of all scripts/fixes for variables used but never defined/exported: nothing else found (only optional overrides with defaults). clover-16 / clover-16-qpr2 do not have shrink-swap.sh and use the older mem-guard (24 GB swap, Ninja), left unchanged. Lesson: test the new gate with a fake tree before pushing, not after.

## 2026-12-20 IST - HUD, retries, SourceForge, Clover 16.2 bpf
- rom-hud / sys-hud (static Rust, fox-relay/gh-hud v0.1.0, sha256 checked) are in scripts/bin on all branches; hud-setup.sh installs them; sys-hud replaces Glances on port 61208. hud.py stays as fallback.
- stage.yml: out-stage download now 3 attempts (run 50460411084 died at stage 3 on a GitHub artifact download). Resumed with resume_from_stage=2 as run 50526973005, finished OK.
- SourceForge: SF_SSH_KEY was the public key (user fixed it, fingerprint SHA256:9R0AKw...). Even so frs/web/shell.sourceforge.net close the connection before the SSH banner, from runners AND from the user's laptop, so it is on SourceForge's side. User said leave it. Manual check: workflow sf-check.yml on main.
- clover-16-qpr2: extras/bpf-less (22 fuck-bpf patches, verified on a runner with patch-check.yml run 50638739355; Connectivity 0013 hand-adapted) + fix 76-bpf-less-kernel.sh applies them and adds ro.bpf.kver_override=5.10.209. Not built. Kernel is still the manifest kernel (no stock-kernel overlay).

## 2026-12-21 IST - new branches elixir-13, elixir-14, cherish-13 (never built)
- Built from the lineage-21 infrastructure. Manifests: Project-Elixir/manifest Tiramisu (A13) / UNO (A14), CherishOS/android_manifest tiramisu. Product aosp_blossom / cherish_blossom is generated by fix 04-product-gen from lineage_blossom.mk (dt trees: kitsunee02/device_xiaomi_blossom lineage-20 for A13, lineage-21 for A14; stock 4.19 kernel).
- Reachability of every manifest project was checked with workflow manifest-check.yml (tools/manifest-check.py on main): elixir-13 1200 ok, cherish-13 1209 ok, elixir-14 1415 ok after two edits.
- Elixir: Project-Elixir/android_system_core does not exist (404) -> dropped, plain AOSP system/core of the manifest tag is used (risk: Elixir's frameworks may expect their fork). Elixir A14: vendor/gms is a private Bitbucket repo and common.mk inherits vendor/gms/products/gms.mk unconditionally -> project dropped, fix 03 stubs an empty gms.mk (vanilla only). Elixir A14 also gets the template's hardware/mediatek + sepolicy_vndr instead of Elixir's own.
- Not verified: any actual build (host toolchain of A13 on the ubuntu-24.04 runner, dt lineage-20 on these ROMs).
- clover-16-qpr2: fix 14 (audio soong string) turned off, QPR2 wants the bool; the clang-r547379 prune problem was already fixed by the user.
