# BPF-less / old-kernel patches (stock 4.19)

Patches copied from https://github.com/techyminati/fuck-bpf (Apache-2.0, see `LICENSE.fuck-bpf`;
the patches themselves derive from several upstream contributors, see that repo's credits).
They were written for Android 16 QPR2, so they are applied best-effort by
`patches/17.0/fixes/76-bpf-less-kernel.sh` (all-or-nothing per patch, with fuzz). Not copied:
kernel config / compatibility matrix patches (the device tree already disables VINTF kernel
enforcement), 4.9/4.14 init.rc reverts, and the keyring workaround reverts.
