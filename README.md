# miku-blossom

*One phone, a lot of CI minutes, and the last word on it.*

This repository is where a Redmi 9A (`blossom`, MT6765, 2 GB of RAM and a very small super partition) got ROMs it was never meant to run: BlissOS, Project Clover, PixelOS, Cherish, HsinOS and more, built on free GitHub runners in resumable stages.

It is wrapping up now. This page is the summary: what was built, how long it took, and where everything lives.

## Where to download

> **Do not flash a ROM just because it has a GitHub release here.** The 30 releases are raw CI output, and many of them are test builds that were never booted or were later replaced. Flash only the ROMs that were released on Telegram ([t.me/realmashes](https://t.me/realmashes)) or on [relay-point.vercel.app](https://relay-point.vercel.app/).

## By the numbers

Snapshot taken 2026-12-26, counted from the Actions history of this repository (wall-clock time of the workflow runs, so failed and cancelled runs count too).

| | |
|---|---|
| First workflow run | 2026-11-25 |
| ROM builds started | 157 finished runs (29 succeeded, 91 failed, 37 cancelled) |
| ROM build time | about 544 hours of runner wall-clock (about 219 hours of it in the runs that succeeded) |
| Configuration checks | 320 runs, about 108 hours |
| GitHub releases published | 30 (CI builds, see the note below) |
| ROM branches | 16 (see below) |

Builds that were still running or not yet started are not in these numbers: BlissOS 17 vanilla was in stage 5, and Project Clover 15, the last ROM, was waiting for its configuration check.

## The ROMs

Each ROM lives on its own branch. Its README says how it is set up, what was built and what to know before flashing.

| Branch | ROM | Android | Releases | State |
|---|---|---|---|---|
| [`bliss-14`](../../tree/bliss-14) | BlissOS (universe) | 14 | 5 (4 vanilla, 1 gms) | built |
| [`bliss-15`](../../tree/bliss-15) | BlissOS (voyager) | 15 | 1 | built once, then dropped (no rebuild planned) |
| [`bliss-16`](../../tree/bliss-16) | BlissOS (waterlily) | 16 | 0 | configured, not built |
| [`bliss-16-qpr2`](../../tree/bliss-16-qpr2) | BlissOS (waterlily-qpr2) | 16 QPR2 | 0 | configured, not built |
| [`bliss-17`](../../tree/bliss-17) | BlissOS (xylobium) | 17 | 4 (vanilla) | built, vanilla only |
| [`clover-15-qpr2`](../../tree/clover-15-qpr2) | Project Clover | 15 QPR2 | 0 | configured, GMS only, not built yet |
| [`clover-16`](../../tree/clover-16) | Project Clover | 16 QPR1 | 1 (gms) | built |
| [`clover-16-qpr2`](../../tree/clover-16-qpr2) | Project Clover | 16 QPR2 | 6 (4 gms, 2 vanilla) | built, the most worked-on branch |
| [`clover-17`](../../tree/clover-17), [`clover-17-qpr2`](../../tree/clover-17-qpr2) | Project Clover | 17 | 0 | parked |
| [`halcyon-17`](../../tree/halcyon-17) | Halcyon | 17 | 0 | configured, vanilla only, not built |
| [`pixel-14`](../../tree/pixel-14) | PixelOS | 14 | 8 (7 gms, 1 vanilla) | built |
| [`cherish-13`](../../tree/cherish-13) | Cherish OS | 13 | 2 (gms) | built |
| [`hsin`](../../tree/hsin) | HsinOS | 15 | 2 | built (older layout) |
| [`lineage-21`](../../tree/lineage-21), [`lilith-14`](../../tree/lilith-14) | LineageOS / Lilith | 14 | 0 | configured, not built |

`claude-notes` holds the running log (`CI-NOTES.md`) of every problem hit along the way and how it was fixed. It is the place to look first when something breaks.

## What this phone taught

- **Space is the limit, not CPU.** The super partition is 4604 MiB. A full Google package on Android 16 and 17 was too tight to trust (the GMS fit test on BlissOS 17 never got past a memory kill), so the newer ROMs are built vanilla and a gapps zip is flashed afterwards.
- **Clover defaults to GMS.** On Clover 16 the `vanilla` variant must pass `WITH_GMS=false`. Two early releases named "vanilla" were really GMS builds.
- **Old vendor blobs meet new libc++.** Android 16 broke `libnvram` and `libsysenv`; shipping the shim library through the build made Soong analysis hang, so it is flashed from recovery instead.
- **A 15 GB runner is tight.** Soong analysis and R8 jobs hit the memory cap, so stages are resumable and `out/` is carried between runners.

## Reusing it

`main` stays a ROM-neutral template: staged, resumable builds, a pinned manifest per run, a release with checksums and the signing keys, and Telegram delivery. [`docs/TEMPLATE.md`](docs/TEMPLATE.md) explains how to start a ROM branch from it.

## Thanks

To the ROM teams (BlissOS, Project Clover, PixelOS, Cherish, HsinOS, LineageOS, Halcyon), to the people whose blossom trees, blobs, kernels and HALs made this possible (Jayedkhan800, HaiKito18, AsTechpro20, the crDroid and Lineage maintainers), and to everyone who flashed these and reported what broke.

Built and maintained by fiyuu (`kitsunee02`), with a lot of help from Claude.
