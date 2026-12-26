# Cherish OS Android 13 (cherish-13) - blossom CI

> **Status:** built
>
> | | |
> |---|---|
> | Releases | 2 releases (gms) |
> | Actions history | 7 build runs, 2 succeeded, about 17 h (counted 2026-12-26; wall-clock, failed and cancelled runs included) |
>
> Android 13 Cherish OS (`tiramisu`).
>
> Back to the [overview](../../tree/main).

`https://github.com/CherishOS/android_manifest` branch `tiramisu`, product `cherish_blossom`, target `bacon`. Device tree: `kitsunee02/device_xiaomi_blossom` branch `lineage-20`
(Lineage-style: fix 04 derives `cherish_blossom.mk` from `lineage_blossom.mk`), stock 4.19 kernel, MediaTek HAL + sepolicy from the
local manifest `manifests/*/device.xml`.

Status: **never built**. The manifest was checked with `tools/manifest-check.py` (git ls-remote of every project) on main's
`manifest-check` workflow on 2026-12-21; see CI-NOTES.md on branch `claude-notes`. Workflows, scripts and the stage/resume
logic are the shared ones of the other branches.
