#!/usr/bin/env bash
# scope: all
# HOTSPOT: no /sys/fs/bpf/tethering maps on the stock kernel; turn BPF tethering offload off so
# traffic uses the iptables NAT path.
set -euo pipefail
f=packages/modules/Connectivity/Tethering/res/values/config.xml
[[ -f "$f" ]] || { echo "[fixups] $f not found, skipping"; exit 0; }
if grep -q 'name="config_tether_enable_bpf_offload">false<' "$f"; then echo "[fixups] bpf offload already off"; exit 0; fi
if grep -q 'name="config_tether_enable_bpf_offload">true<' "$f"; then
  sed -i 's|\(name="config_tether_enable_bpf_offload">\)true<|\1false<|' "$f"
  echo "[fixups] tethering: BPF offload disabled"
else echo "::warning::config_tether_enable_bpf_offload not found in $f, NOT applied"; fi
