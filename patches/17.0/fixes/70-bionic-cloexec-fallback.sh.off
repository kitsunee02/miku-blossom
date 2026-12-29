#!/usr/bin/env bash
# scope: all
# HOTSPOT: stock 4.19 has no close_range(); bionic posix_spawn(POSIX_SPAWN_CLOEXEC_DEFAULT) then
# _exit(127)s, so netd's dnsmasq/clatd die and the hotspot shuts off ~1s after LTE DNS arrives.
# Fall back to an fcntl(FD_CLOEXEC) loop when close_range() fails.
set -euo pipefail
python3 -I - <<'PY'
from pathlib import Path
p = Path("bionic/libc/bionic/spawn.cpp")
if not p.is_file():
    print(f"[fixups] {p} not found, skipping"); raise SystemExit(0)
s = p.read_text(encoding="utf-8")
if "fixups: cloexec fcntl fallback" in s:
    print("[fixups] bionic cloexec fallback already applied"); raise SystemExit(0)
old = "    if (close_range(3, ~0U, CLOSE_RANGE_CLOEXEC)) _exit(127);\n"
new = """    if (close_range(3, ~0U, CLOSE_RANGE_CLOEXEC)) {
      // fixups: cloexec fcntl fallback (kernel < 5.11 returns ENOSYS)
      struct rlimit m;
      int max = getrlimit(RLIMIT_NOFILE, &m) ? 1000000 : m.rlim_max;
      for (int i = 3; i < max; ++i) {
        int v = fcntl(i, F_GETFD);
        if (v != -1) fcntl(i, F_SETFD, v | FD_CLOEXEC);
      }
    }
"""
if s.count(old) != 1:
    print("::warning::bionic spawn.cpp close_range line not found, hotspot fix NOT applied"); raise SystemExit(0)
p.write_text(s.replace(old, new), encoding="utf-8")
print("[fixups] bionic: close_range fcntl fallback applied")
PY
