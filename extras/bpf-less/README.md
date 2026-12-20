# BPF-less patches for Clover 16 QPR2 (stock 4.19 kernel)

Source: https://github.com/techyminati/fuck-bpf (Apache-2.0, `LICENSE.fuck-bpf`), written for Android 16 QPR2.
**Only the patch files are here. Nothing applies them yet** (no fix script), so a build is not affected.

Checked on 2026-12-20 with `git apply` in series order against the branch-16-qpr2 tips of The-Clover-Project
`frameworks_native`, `packages_modules_Connectivity`, `system_core` and the pinned Lineage `android_system_bpf`
(6c5f4f8), and on a real runner (workflow `patch-check.yml` on main, run 50638739355) against all 22 patches including AOSP
`DnsResolver`, `apex` and `netd` at android-16.0.0_r4: all 22 apply cleanly, in the order of the file names. Not compiled.

| Project | Patches | State |
|---|---|---|
| frameworks/native | 0001 | applies |
| packages/modules/Connectivity | 0001-0011, 0014 | apply |
| packages/modules/Connectivity | 0013 | upstream copy fails on Clover's fork (last hunk); this copy is hand-adapted, applies after 0001-0011, 0014 applies after it |
| system/bpf | 0002-0004 | apply |
| system/core | 0002 | applies |
| packages/modules/DnsResolver, system/apex, system/netd | 0001 (+0002 netd) | apply (AOSP android-16.0.0_r4) |

## Left out on purpose
- Connectivity 0012 (Tethering VPN toggle): does not apply, not boot related.
- system/bpf 0001 (hardcode kernel 5.10): Lineage's `system/bpf` already has "Allow overriding kernel version".
  Put `ro.bpf.kver_override=5.10.209` in the device's product props instead.
- kernel/configs and hardware/interfaces matrices: the device tree already disables VINTF kernel enforcement.
- system/core 0001/0003/0004 and system/vold 0001 (4.9/4.14 init.rc and keyring reverts): do not apply, not needed on 4.19.

Apply in file-name order inside each project: `git -C <project> apply <patch>`.
