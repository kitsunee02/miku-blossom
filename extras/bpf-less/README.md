# BPF-less / old-kernel patches (stock 4.19)

Patches copied from https://github.com/techyminati/fuck-bpf (Apache-2.0, see `LICENSE.fuck-bpf`;
the patches themselves derive from several upstream contributors, see that repo's credits).
They were written for Android 16 QPR2, so they are applied best-effort by
`patches/17.0/fixes/76-bpf-less-kernel.sh` (all-or-nothing per patch, with fuzz). Not copied:
kernel config / compatibility matrix patches (the device tree already disables VINTF kernel
enforcement), 4.9/4.14 init.rc reverts, and the keyring workaround reverts.

## Not vendored / hand-ported (after the first build failed to compile)
- Connectivity `0012` (Tethering VPN toggle): its hunk does not fit A17 (syntax error), not boot related, dropped.
- system/bpf `0001` (hardcode kernel 5.10): the hunk lands in the wrong function on A17, so `76-bpf-less-kernel.sh` makes `kernel_version()` return 5.10.209 by hand.
- Connectivity `0001`: `isOk(ret)` does not exist on A17 (`Result<void>`), the vendored copy uses `ret.ok()`/`ret2.ok()`.
Lesson: a patch that applies can still fail to compile. Check the resulting hunks.
