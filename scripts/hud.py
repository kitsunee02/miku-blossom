import os, time, json, shutil, glob
from datetime import datetime, timezone, timedelta

OUT = os.environ.get("HUD_OUT", "/home/runner/rom/src/out")
PB = f"{OUT}/build_progress.pb"
STATE = f"/tmp/out_mon_state_{os.getuid()}_{os.getppid()}.json"   # one per watch instance, so the web and SSH views do not disturb each other

cols, _ = shutil.get_terminal_size((130, 36))
W = max(105, cols - 2)

R, DIM, BLU, CYN, GRN, YLW, WHT = "\033[0m", "\033[1;90m", "\033[1;34m", "\033[1;36m", "\033[1;32m", "\033[1;33m", "\033[1;37m"

rom_label, dev_name = "AOSP // BUILD MONITOR", ""
vfiles = glob.glob(f"{OUT}/soong/soong.*.variables")
if vfiles:
    parts = os.path.basename(vfiles[0]).replace("soong.", "").replace(".variables", "").split("_")
    if len(parts) >= 2:
        rom_label = f"{parts[0].upper()} // {parts[-1].upper()}"
        dev_name = parts[-1]
    else:
        rom_label = parts[0].upper()

ist = timezone(timedelta(hours=5, minutes=30))
now_str = datetime.now(ist).strftime("%I:%M:%S %p IST")

up_sec = int(float(open("/proc/uptime").read().split()[0]))
uh, rem_s = divmod(up_sec, 3600)
um, us = divmod(rem_s, 60)
up_str = f"{uh}h {um:02d}m {us:02d}s"

def get_mem():
    m = {l.split(":")[0]: int(l.split(":")[1].strip().split()[0]) * 1024 for l in open("/proc/meminfo")}
    rt, st = m.get("MemTotal", 1), m.get("SwapTotal", 1)
    return rt - m.get("MemAvailable", 0), rt, st - m.get("SwapFree", 0), st

def read_pb():
    try:
        b = open(PB, "rb").read()
        d, i = {}, 0
        while i < len(b):
            t = b[i]; i += 1; v = s = 0
            while True:
                x = b[i]; i += 1; v |= (x & 0x7f) << s
                if not (x & 0x80): break
                s += 7
            d[t >> 3] = v
        return d.get(1, 0), d.get(2, 0)
    except Exception: return 0, 0

def dir_size(path):
    total, stack = 0, [path]
    while stack:
        curr = stack.pop()
        try:
            with os.scandir(curr) as it:
                for entry in it:
                    try:
                        if entry.is_symlink(): continue
                        if entry.is_file(follow_symlinks=False): total += entry.stat(follow_symlinks=False).st_size
                        elif entry.is_dir(follow_symlinks=False): stack.append(entry.path)
                    except OSError: pass
        except OSError: pass
    return total

def fmt(n):
    for u in ["B", "KiB", "MiB", "GiB", "TiB"]:
        if n < 1024: return f"{n:.2f} {u}" if u not in ("B", "KiB") else f"{n:.0f} {u}"
        n /= 1024
    return f"{n:.2f} PiB"

def bar(pct, width):
    w = max(10, width)
    filled = int(round(w * min(100.0, max(0.0, pct)) / 100.0))
    return f"{GRN}{"━" * filled}{DIM}{"─" * (w - filled)}{R}"

def top_procs(limit=12):
    procs, psz = [], os.sysconf("SC_PAGE_SIZE")
    for pid in os.listdir("/proc"):
        if not pid.isdigit(): continue
        try:
            s = open(f"/proc/{pid}/stat").read()
            lp, rp = s.find("("), s.rfind(")")
            f = s[rp+2:].split()
            rss = int(f[21]) * psz
            if rss > 15 * 1024 * 1024: procs.append((rss, f[0], pid, s[lp+1:rp]))
        except Exception: pass
    procs.sort(reverse=True)
    return procs[:limit]

tot, cur = read_pb()
rem = max(0, tot - cur)
pct = (cur * 100.0 / tot) if tot else 0.0

# Auto-detect phase: Analyze (< 2000 targets) vs Ninja Compile (> 2000 targets)
phase = "COMPILING" if tot > 2000 else "ANALYZING"
phase_col = GRN if phase == "COMPILING" else YLW

if not os.path.isdir(OUT):
    print(f"{YLW}Waiting for the build output folder: {OUT}{R}")
    raise SystemExit
items = []
for e in os.scandir(OUT):
    try:
        is_d = e.is_dir(follow_symlinks=False)
        items.append((dir_size(e.path) if is_d else e.stat(follow_symlinks=False).st_size, e.name, is_d))
    except OSError: pass
items.sort(reverse=True)
grand_total = sum(x[0] for x in items)
clean_items = [x for x in items if x[0] > 0 and not x[1].endswith((".lock", "_hash"))][:22]

now_ts = time.time()
st = {"ts": 0, "sz": 0, "phase": "", "p_ts": 0, "p_cur": 0}
try: st.update(json.load(open(STATE)))
except Exception: pass

delta_str = "--"
if st["ts"] > 0 and now_ts > st["ts"]:
    diff = grand_total - st["sz"]
    delta_str = f"+{fmt(diff)} ({fmt(diff/(now_ts - st["ts"]))}/s)" if diff > 0 else "+0 B/s"

# Reset phase baseline automatically when switching from ANALYZING -> COMPILING
if st["phase"] != phase or cur < st["p_cur"]:
    st["phase"], st["p_ts"], st["p_cur"] = phase, now_ts, cur

rate_str, eta_str = "--", "--"
elapsed_p = now_ts - st["p_ts"]
done_p = cur - st["p_cur"]
if phase == "COMPILING" and elapsed_p > 5 and done_p > 0:
    tpm = (done_p / elapsed_p) * 60.0
    rate_str = f"{tpm:.0f} targets/m"
    eta_s = int(rem / (done_p / elapsed_p))
    eh, er = divmod(eta_s, 3600)
    em, _ = divmod(er, 60)
    eta_str = f"~{eh}h {em:02d}m"

st["ts"], st["sz"] = now_ts, grand_total
json.dump(st, open(STATE, "w"))

ram_u, ram_t, swp_u, swp_t = get_mem()
st_root = os.statvfs("/")
dsk_t = st_root.f_blocks * st_root.f_frsize
dsk_u = dsk_t - (st_root.f_bavail * st_root.f_frsize)

print(f"{BLU}╭{"─" * (W - 2)}╮{R}")
tl_raw = f" {rom_label}  [{phase}]"
tr_raw = f"{now_str}  │  UPTIME: {up_str} "
pad_top = max(1, W - 2 - len(tl_raw) - len(tr_raw))
print(f"{BLU}│{CYN} {rom_label}  {phase_col}[{phase}]{R}{" " * pad_top}{WHT}{tr_raw}{BLU}│{R}")
print(f"{BLU}├{"─" * (W - 2)}┤{R}")

if phase == "COMPILING":
    stxt = f"  [{pct:5.1f}% {cur}/{tot}]  Left: {rem} ({100.0 - pct:.1f}%)  │  {rate_str}  │  ETA: {eta_str}"
else:
    stxt = f"  [{pct:5.1f}% {cur}/{tot}]  Left: {rem} ({100.0 - pct:.1f}%)"
print(f"{BLU}│{R}  {YLW}PROGRESS:{R} {bar(pct, max(12, W - 16 - len(stxt)))}{WHT}{stxt}{R}")
print(f"{BLU}│{R}  {CYN}OUT SIZE:{R} {GRN}{fmt(grand_total)}{R} {YLW}{delta_str}{R}  {DIM}│{R}  {BLU}RAM:{R} {WHT}{fmt(ram_u)}/{fmt(ram_t)}{R} ({YLW}{ram_u*100/max(ram_t,1):.0f}%{R})  {CYN}SWAP:{R} {WHT}{fmt(swp_u)}/{fmt(swp_t)}{R} ({YLW}{swp_u*100/max(swp_t,1):.0f}%{R})  {BLU}DISK:{R} {WHT}{fmt(dsk_u)}/{fmt(dsk_t)}{R} ({YLW}{dsk_u*100/max(dsk_t,1):.0f}%{R})")
print(f"{BLU}╰{"─" * (W - 2)}╯{R}\n")

right_lines = []
shards = glob.glob(f"{OUT}/soong/build.*.ninja")
if shards:
    sh_sz = sum(os.path.getsize(f) for f in shards if os.path.exists(f))
    right_lines.append(f"{CYN}SOONG SHARDS ({len(shards)} files):{R} {GRN}{fmt(sh_sz)}{R}")

if dev_name and os.path.isdir(f"{OUT}/target/product/{dev_name}"):
    pdir = f"{OUT}/target/product/{dev_name}"
    zips = [os.path.basename(z) for z in glob.glob(f"{pdir}/*.zip")]
    right_lines.append(f"{CYN}PRODUCT OUTPUT ({dev_name}):{R} {GRN}{fmt(dir_size(pdir))}{R} {DIM}{zips[0] if zips else ""}{R}")

right_lines += ["", f"{BLU}ACTIVE PROCESSES (BY MEMORY):{R}"]
for rss, st_p, pid, comm in top_procs(12):
    right_lines.append(f"  {YLW}{fmt(rss):>10}{R}  {GRN if st_p != "D" else YLW}[{st_p}]{R}  {WHT}{comm}{R} {DIM}({pid}){R}")

col_w = (W - 4) // 2
for idx in range(max(len(clean_items), len(right_lines))):
    if idx < len(clean_items):
        sz1, n1, d1 = clean_items[idx]
        left_s = f"  {GRN}{fmt(sz1):>10}{R}  {BLU if d1 else WHT}{(n1 + ("/" if d1 else ""))[:col_w-15]:<{col_w-15}}{R}"
    else:
        left_s = " " * col_w
    right_s = f"{DIM}│{R}  {right_lines[idx]}" if idx < len(right_lines) else f"{DIM}│{R}"
    print(f"{left_s}  {right_s}")
