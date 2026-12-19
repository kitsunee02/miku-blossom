#!/usr/bin/env python3
"""Inset Tokyo Night build dashboard.

Run: python3 rom_build_monitor.py
The centered dashboard sits inside an inset outer frame. Only changed rows are
redrawn; the bottom-right red LIVE indicator pulses once per second.
"""

import glob
import os
import re
import shutil
import signal
import sys
import threading
import time
import unicodedata
from functools import lru_cache
from datetime import datetime, timedelta, timezone

# ---------------------------------------------------------------------------
# Configuration
# ---------------------------------------------------------------------------
OUT = os.environ.get("HUD_OUT", "/home/runner/rom/src/out")


def env_float(name, default, minimum):
    """Read a numeric setting without letting a typo crash the monitor."""
    try:
        value = float(os.environ.get(name, str(default)))
        if not (value >= minimum):  # also rejects NaN
            return default
        return value
    except (TypeError, ValueError):
        return default


REFRESH_SEC = max(0.25, env_float("HUD_REFRESH", 1.0, 0.25))
SIZE_SCAN_SEC = max(0.0, env_float("HUD_SIZE_SCAN", 120.0, 0.0))
SIZE_SCAN_DELAY = max(0.0, env_float("HUD_SIZE_SCAN_DELAY", 10.0, 0.0))
PROC_SCAN_SEC = max(0.0, env_float("HUD_PROC_SCAN", 10.0, 0.0))
LABEL_SCAN_SEC = max(5.0, env_float("HUD_LABEL_SCAN", 30.0, 5.0))
MEM_SCAN_SEC = max(1.0, env_float("HUD_MEM_SCAN", 3.0, 1.0))
MAX_DIRS = 5
MAX_PROCS = 6
IST = timezone(timedelta(hours=5, minutes=30))
IS_TTY = sys.stdout.isatty() and os.environ.get("TERM", "") != "dumb"

# Tokyo Night palette. No forced terminal background; it blends with the user's
# own terminal while keeping the familiar Tokyo Night foreground colours.
USE_COLOR = IS_TTY and "NO_COLOR" not in os.environ and os.environ.get("TERM", "") != "dumb"
if USE_COLOR:
    RESET = "\033[0m"
    BOLD = "\033[1m"
    DIM = "\033[38;2;86;95;137m"       # storm grey
    FG = "\033[38;2;192;202;245m"        # foreground
    BLUE = "\033[38;2;122;162;247m"      # blue
    CYAN = "\033[38;2;125;207;255m"      # cyan
    PURPLE = "\033[38;2;187;154;247m"    # purple
    GREEN = "\033[38;2;158;206;106m"     # leaf green
    YELLOW = "\033[38;2;224;175;104m"    # orange/yellow
    RED = "\033[38;2;247;118;142m"        # red
    RED_DIM = "\033[38;2;190;76;105m"     # dim red, still visible
    BORDER = "\033[38;2;65;72;104m"       # border
    BAR_EMPTY = "\033[38;2;49;55;82m"     # dark slate
else:
    RESET = BOLD = DIM = FG = BLUE = CYAN = PURPLE = GREEN = YELLOW = RED = ""
    RED_DIM = BORDER = BAR_EMPTY = ""

ANSI_RE = re.compile(r"\x1b\[[0-?]*[ -/]*[@-~]")


def read_text(path):
    try:
        with open(path, "r", encoding="ascii") as stream:
            return stream.read().strip()
    except (OSError, UnicodeError):
        return None


def cgroup_paths():
    """Return cgroup paths, preferring an explicitly requested build cgroup."""
    v2_path = None
    v1_paths = {}
    raw = read_text("/proc/self/cgroup") or ""
    for line in raw.splitlines():
        try:
            hierarchy, controllers, relative = line.split(":", 2)
        except ValueError:
            continue
        relative = relative.lstrip("/")
        if hierarchy == "0" and not controllers:
            v2_path = os.path.join("/sys/fs/cgroup", relative)
        else:
            for controller in controllers.split(","):
                if controller:
                    v1_paths[controller] = os.path.join(
                        "/sys/fs/cgroup", controller, relative
                    )
    # The build may be placed in its own cgroup while this monitor remains
    # outside it. Prefer HUD_CGROUP, then the runner's conventional build group.
    explicit = os.environ.get("HUD_CGROUP", "").strip()
    if explicit:
        candidate = os.path.abspath(explicit)
        if os.path.isdir(candidate):
            v2_path = candidate
    elif os.path.isdir("/sys/fs/cgroup/blossombuild"):
        candidate = "/sys/fs/cgroup/blossombuild"
        if os.path.exists(os.path.join(candidate, "memory.current")):
            v2_path = candidate
    return v2_path, v1_paths


CGROUP_V2, CGROUP_V1 = cgroup_paths()


def read_int_file(path):
    raw = read_text(path)
    if raw is None or raw == "max":
        return None
    try:
        return int(raw)
    except ValueError:
        return None


def cgroup_memory():
    """Return (RAM used, RAM limit, swap used, swap limit) when limited."""
    if CGROUP_V2:
        current = read_int_file(os.path.join(CGROUP_V2, "memory.current"))
        limit = read_int_file(os.path.join(CGROUP_V2, "memory.max"))
        if current is not None and limit and 0 < limit < (1 << 60):
            swap_current = read_int_file(os.path.join(CGROUP_V2, "memory.swap.current"))
            swap_limit = read_int_file(os.path.join(CGROUP_V2, "memory.swap.max"))
            if swap_current is None or swap_limit is None or swap_limit >= (1 << 60):
                swap_current = swap_limit = None
            return current, limit, swap_current, swap_limit

    memory_base = CGROUP_V1.get("memory")
    if memory_base:
        current = read_int_file(os.path.join(memory_base, "memory.usage_in_bytes"))
        limit = read_int_file(os.path.join(memory_base, "memory.limit_in_bytes"))
        if current is not None and limit and 0 < limit < (1 << 60):
            memsw_current = read_int_file(os.path.join(memory_base, "memory.memsw.usage_in_bytes"))
            memsw_limit = read_int_file(os.path.join(memory_base, "memory.memsw.limit_in_bytes"))
            if memsw_current is not None and memsw_limit and memsw_limit < (1 << 60):
                return current, limit, max(0, memsw_current - current), max(0, memsw_limit - limit)
            return current, limit, None, None
    return None


def effective_cpu_count():
    """Estimate usable CPU cores, respecting affinity and cgroup quotas."""
    try:
        cores = float(len(os.sched_getaffinity(0)))
    except (AttributeError, OSError):
        cores = float(os.cpu_count() or 1)

    if CGROUP_V2:
        raw = read_text(os.path.join(CGROUP_V2, "cpu.max"))
        if raw:
            parts = raw.split()
            if len(parts) == 2 and parts[0] != "max":
                try:
                    quota, period = int(parts[0]), int(parts[1])
                    if quota > 0 and period > 0:
                        cores = min(cores, quota / period)
                except ValueError:
                    pass
    else:
        cpu_base = CGROUP_V1.get("cpu")
        if cpu_base:
            quota = read_int_file(os.path.join(cpu_base, "cpu.cfs_quota_us"))
            period = read_int_file(os.path.join(cpu_base, "cpu.cfs_period_us"))
            if quota and period and quota > 0 and period > 0:
                cores = min(cores, quota / period)
    return max(0.1, cores)


CPU_CORES = effective_cpu_count()

# Shared state for the optional OUT scanner. The display loop only reads the
# last completed snapshot; it never waits for a recursive directory walk.
scan_lock = threading.Lock()
scan_state = {
    "running": False,
    "last_started": 0.0,
    "last_finished": 0.0,
    "version": 0,
    "result": None,
    "error": "",
}
scan_stop = threading.Event()
scan_thread = None


@lru_cache(maxsize=8192)
def visible_width(value):
    """Return terminal-cell width, ignoring ANSI sequences (cached)."""
    plain = ANSI_RE.sub("", value)
    if plain.isascii():
        return len(plain)
    width = 0
    for char in plain:
        if unicodedata.combining(char):
            continue
        width += 2 if unicodedata.east_asian_width(char) in ("W", "F") else 1
    return width


def _clip_plain(text, limit):
    """Clip a plain-text segment; only iterates characters when clipping is needed."""
    full_width = visible_width(text)
    if full_width <= limit:
        return text, full_width, False

    output = []
    used = 0
    for char in text:
        if unicodedata.combining(char):
            char_width = 0
        elif ord(char) < 128:
            char_width = 1
        else:
            char_width = 2 if unicodedata.east_asian_width(char) in ("W", "F") else 1
        if used + char_width > limit:
            if used < limit:
                output.append("…")
                used += 1
            return "".join(output), used, True
        output.append(char)
        used += char_width
    return "".join(output), used, False


@lru_cache(maxsize=4096)
def clip_ansi(value, limit):
    """Clip styled text efficiently, preserving ANSI codes and cell widths."""
    if limit <= 0:
        return ""

    output = []
    used = 0
    position = 0
    for match in ANSI_RE.finditer(value):
        segment = value[position:match.start()]
        clipped, width, overflow = _clip_plain(segment, limit - used)
        output.append(clipped)
        used += width
        if overflow:
            output.append(RESET)
            return "".join(output)
        output.append(match.group(0))
        position = match.end()

    segment = value[position:]
    clipped, _width, overflow = _clip_plain(segment, limit - used)
    output.append(clipped)
    output.append(RESET)
    return "".join(output)


def fmt_bytes(value):
    value = float(max(0, value))
    for unit in ("B", "KiB", "MiB", "GiB", "TiB"):
        if value < 1024 or unit == "TiB":
            return f"{value:.1f} {unit}" if unit not in ("B", "KiB") else f"{value:.0f} {unit}"
        value /= 1024
    return f"{value:.1f} PiB"


def fmt_duration(seconds):
    seconds = max(0, int(seconds))
    days, seconds = divmod(seconds, 86400)
    hours, seconds = divmod(seconds, 3600)
    minutes, seconds = divmod(seconds, 60)
    if days:
        return f"{days}d {hours:02d}h {minutes:02d}m"
    return f"{hours}h {minutes:02d}m {seconds:02d}s"


def read_varint(data, pos):
    value = 0
    shift = 0
    while pos < len(data) and shift <= 63:
        byte = data[pos]
        pos += 1
        value |= (byte & 0x7F) << shift
        if byte < 0x80:
            return value, pos
        shift += 7
    raise ValueError("invalid or truncated protobuf varint")


def read_progress(previous=(0, 0)):
    """Read BuildProgress protobuf varint fields 1 and 2."""
    path = os.path.join(OUT, "build_progress.pb")
    try:
        with open(path, "rb") as stream:
            raw = stream.read(256 * 1024)
        values = {}
        pos = 0
        while pos < len(raw):
            tag, pos = read_varint(raw, pos)
            field_number, wire_type = tag >> 3, tag & 7
            if field_number == 0:
                raise ValueError("invalid protobuf field number")
            if wire_type == 0:
                value, pos = read_varint(raw, pos)
                if field_number in (1, 2):
                    values[field_number] = value
            elif wire_type == 1:
                pos += 8
            elif wire_type == 2:
                length, pos = read_varint(raw, pos)
                pos += length
            elif wire_type == 5:
                pos += 4
            else:
                raise ValueError("unsupported protobuf wire type")
            if pos > len(raw):
                raise ValueError("truncated protobuf field")
        return (values.get(1, previous[0]), values.get(2, previous[1])), True
    except FileNotFoundError:
        # A removed progress file means this stage has not published progress.
        # Do not keep displaying the previous stage's counters as current.
        return (0, 0), False
    except (OSError, ValueError, IndexError):
        # build_progress.pb may be replaced while Soong is writing it.
        return previous, os.path.isfile(path)


def get_memory():
    """Prefer the monitor's cgroup limit; otherwise report host memory."""
    values = {}
    try:
        with open("/proc/meminfo", "r", encoding="ascii") as stream:
            for line in stream:
                key, raw = line.split(":", 1)
                parts = raw.strip().split()
                if parts:
                    values[key] = int(parts[0]) * 1024
    except (OSError, ValueError):
        values = {}

    ram_total = values.get("MemTotal", 0)
    ram_used = max(0, ram_total - values.get("MemAvailable", values.get("MemFree", 0)))
    swap_total = values.get("SwapTotal", 0)
    swap_used = max(0, swap_total - values.get("SwapFree", 0))
    ram_scope = "HOST"
    swap_scope = "HOST"

    limited = cgroup_memory()
    if limited:
        cg_used, cg_limit, cg_swap_used, cg_swap_limit = limited
        ram_used, ram_total = cg_used, cg_limit
        ram_scope = "BUILD CGROUP" if os.environ.get("HUD_CGROUP") or CGROUP_V2 == "/sys/fs/cgroup/blossombuild" else "CGROUP"
        if cg_swap_used is not None and cg_swap_limit is not None:
            swap_used, swap_total = cg_swap_used, cg_swap_limit
            swap_scope = "CGROUP"

    return ram_used, ram_total, swap_used, swap_total, ram_scope, swap_scope


def get_cpu_load():
    try:
        return float(os.getloadavg()[0]), CPU_CORES
    except (AttributeError, OSError):
        return 0.0, CPU_CORES


def get_disk(path):
    try:
        stats = os.statvfs(path)
    except OSError:
        stats = os.statvfs("/")
    total = stats.f_blocks * stats.f_frsize
    used = total - stats.f_bavail * stats.f_frsize
    return used, total


class ScanCancelled(Exception):
    """Raised when the monitor is exiting during a background OUT scan."""


def directory_size(root, stop_event=None):
    """Iterative, cancellable walk; skips symlinks and tolerates disappearing files."""
    total = 0
    pending = [root]
    while pending:
        if stop_event is not None and stop_event.is_set():
            raise ScanCancelled
        current = pending.pop()
        try:
            with os.scandir(current) as entries:
                for entry in entries:
                    if stop_event is not None and stop_event.is_set():
                        raise ScanCancelled
                    try:
                        if entry.is_symlink():
                            continue
                        if entry.is_file(follow_symlinks=False):
                            total += entry.stat(follow_symlinks=False).st_size
                        elif entry.is_dir(follow_symlinks=False):
                            pending.append(entry.path)
                    except OSError:
                        pass
        except ScanCancelled:
            raise
        except OSError:
            pass
    return total


def detect_build():
    """Infer ROM/device from Soong's generated variables filename."""
    pattern = os.path.join(OUT, "soong", "soong.*.variables")
    files = glob.glob(pattern)
    if not files:
        return "AOSP // BUILD", ""
    try:
        newest = max(files, key=os.path.getmtime)
    except OSError:
        return "AOSP // BUILD", ""
    filename = os.path.basename(newest)
    target = filename[len("soong."):-len(".variables")]
    parts = target.split("_", 1)
    rom = parts[0].upper() if parts else "AOSP"
    device = parts[1].split("-", 1)[0] if len(parts) > 1 else ""
    return (f"{rom} // {device.upper()}" if device else rom), device


def top_processes(limit=MAX_PROCS):
    found = []
    page_size = os.sysconf("SC_PAGE_SIZE")
    try:
        pids = os.listdir("/proc")
    except OSError:
        return found

    for pid in pids:
        if not pid.isdigit():
            continue
        try:
            with open(f"/proc/{pid}/stat", "r", encoding="utf-8") as stream:
                stat = stream.read()
            left, right = stat.find("("), stat.rfind(")")
            if left < 0 or right <= left:
                continue
            fields = stat[right + 2:].split()
            state = fields[0]
            rss = int(fields[21]) * page_size
            if rss >= 20 * 1024 * 1024:
                found.append((rss, state, pid, stat[left + 1:right]))
        except (OSError, ValueError, IndexError):
            pass

    found.sort(key=lambda item: item[0], reverse=True)
    return found[:limit]


def scan_output(device, stop_event=None):
    """Build a size snapshot. This is the monitor's most I/O-heavy operation."""
    items = []
    if os.path.isdir(OUT):
        try:
            with os.scandir(OUT) as entries:
                for entry in entries:
                    if stop_event is not None and stop_event.is_set():
                        raise ScanCancelled
                    try:
                        is_dir = entry.is_dir(follow_symlinks=False)
                        size = directory_size(entry.path, stop_event) if is_dir else entry.stat(follow_symlinks=False).st_size
                        items.append((size, entry.name, is_dir))
                    except OSError:
                        pass
        except OSError:
            pass

    items.sort(key=lambda item: item[0], reverse=True)
    visible_items = [item for item in items if item[0] and not item[1].endswith((".lock", "_hash"))][:MAX_DIRS]
    grand_total = sum(item[0] for item in items)

    shard_files = glob.glob(os.path.join(OUT, "soong", "build.*.ninja"))
    shard_size = 0
    shard_count = 0
    for path in shard_files:
        try:
            shard_size += os.path.getsize(path)
            shard_count += 1
        except OSError:
            pass

    product_dir = os.path.join(OUT, "target", "product", device) if device else ""
    product_zip = ""
    product_zip_size = 0
    product_zip_count = 0
    latest_zip_mtime = -1.0
    if product_dir and os.path.isdir(product_dir):
        try:
            with os.scandir(product_dir) as entries:
                for entry in entries:
                    if entry.is_file(follow_symlinks=False) and entry.name.endswith(".zip"):
                        try:
                            stat = entry.stat(follow_symlinks=False)
                            product_zip_count += 1
                            if stat.st_mtime >= latest_zip_mtime:
                                latest_zip_mtime = stat.st_mtime
                                product_zip_size = stat.st_size
                                product_zip = entry.name
                        except OSError:
                            pass
        except OSError:
            pass

    return {
        "items": visible_items,
        "total": grand_total,
        "shard_count": shard_count,
        "shard_size": shard_size,
        "product_zip": product_zip,
        "product_zip_size": product_zip_size,
        "product_zip_count": product_zip_count,
    }


def scan_worker(device):
    try:
        # Lower this thread's scheduling priority where Linux permits it.
        try:
            os.setpriority(os.PRIO_PROCESS, threading.get_native_id(), 10)
        except (AttributeError, OSError):
            pass
        result = scan_output(device, scan_stop)
        error = ""
    except ScanCancelled:
        result, error = None, ""
    except Exception as exc:
        result = None
        error = str(exc)

    with scan_lock:
        scan_state["result"] = result if result is not None else scan_state["result"]
        scan_state["error"] = error
        scan_state["last_finished"] = time.monotonic()
        scan_state["version"] += 1
        scan_state["running"] = False


def request_size_scan(device, now, launch_time):
    global scan_thread
    if SIZE_SCAN_SEC <= 0 or scan_stop.is_set() or now - launch_time < SIZE_SCAN_DELAY:
        return
    with scan_lock:
        last_scan = scan_state["last_finished"] or scan_state["last_started"]
        due = not scan_state["last_started"] or now - last_scan >= SIZE_SCAN_SEC
        if scan_state["running"] or not due:
            return
        scan_state["running"] = True
        scan_state["last_started"] = now
    scan_thread = threading.Thread(
        target=scan_worker, args=(device,), name="out-size-scan", daemon=True
    )
    try:
        scan_thread.start()
    except RuntimeError as exc:
        with scan_lock:
            scan_state["running"] = False
            scan_state["error"] = f"could not start scanner: {exc}"


def safe_percent(used, total):
    return min(100.0, max(0.0, used * 100.0 / total)) if total else 0.0


def progress_bar(percent, width):
    width = max(8, width)
    percent = min(100.0, max(0.0, percent))
    filled = int(width * percent / 100.0)
    return f"{PURPLE}{'━' * filled}{BAR_EMPTY}{'─' * (width - filled)}{RESET}"


def make_box_row(content, width):
    """Render one row of the centered dashboard panel."""
    inner = max(1, width - 4)
    clipped = clip_ansi(content, inner)
    used = min(inner, visible_width(clipped))
    return f"{BORDER}│{RESET} {clipped}{' ' * max(0, inner - used)} {BORDER}│{RESET}"


def make_panel_border(width, left="├", right="┤"):
    return f"{BORDER}{left}{'─' * max(1, width - 2)}{right}{RESET}"


def center_text(value, width):
    return " " * max(0, (width - visible_width(value)) // 2) + value


def build_panel(data, panel_width, max_rows, now_mono):
    """Build the compact, centered information panel (not the screen frame)."""
    inner = max(1, panel_width - 4)
    total, current = data["progress"]
    remaining = max(0, total - current)
    percent = min(100.0, current * 100.0 / total) if total else 0.0
    phase = "COMPILING" if total > 2000 else "ANALYZING"
    phase_color = CYAN if phase == "COMPILING" else YELLOW

    baseline = data["baseline"]
    # siso keeps lowering the total while it prunes up-to-date steps (228,005 -> 227,394 ...), so a changing total
    # must NOT reset the rate window, or RATE/ETA stay at "--" forever.
    if baseline["phase"] != phase or current < baseline["current"]:
        baseline.update({"phase": phase, "started": now_mono, "current": current, "total": total})

    elapsed = now_mono - baseline["started"]
    completed = current - baseline["current"]
    rate_text = "-- targets/min"
    eta_text = "--"
    if phase == "COMPILING" and elapsed >= 5 and completed > 0:
        rate = completed / elapsed * 60.0
        rate_text = f"{rate:,.0f} targets/min"
        seconds_left = int(remaining / (completed / elapsed)) if remaining else 0
        eta_text = fmt_duration(seconds_left)

    ram_used, ram_total, swap_used, swap_total, memory_scope, swap_scope = data["memory"]
    disk_used, disk_total = data["disk"]
    load_1m, cpu_cores = data["cpu"]
    ram_pct = safe_percent(ram_used, ram_total)
    swap_pct = safe_percent(swap_used, swap_total)
    disk_pct = safe_percent(disk_used, disk_total)

    snap = data["scan"]
    result = snap["result"]
    if SIZE_SCAN_SEC <= 0:
        scan_label = "size scan off"
    elif snap["error"]:
        scan_label = "last scan error"
    elif snap["running"]:
        scan_label = "scan running"
    elif snap["last_finished"]:
        scan_label = f"snapshot {int(max(0, now_mono - snap['last_finished']))}s ago"
    else:
        scan_label = "waiting for snapshot"

    # A single resource row on wide panels; split it on narrow terminals so
    # none of the RAM / swap / disk values are silently clipped.
    resource_lines = []
    ram_swap = (
        f"{BLUE}RAM [{memory_scope}]{RESET}  "
        f"{FG}{fmt_bytes(ram_used)}/{fmt_bytes(ram_total)}{RESET} "
        f"{YELLOW}{ram_pct:.0f}%{RESET}   {PURPLE}SWAP{RESET} "
        f"{DIM}[{swap_scope}]{RESET}  {FG}{fmt_bytes(swap_used)}/{fmt_bytes(swap_total)}{RESET} "
        f"{YELLOW}{swap_pct:.0f}%{RESET}"
    )
    disk_line = (
        f"{CYAN}DISK{RESET}  {FG}{fmt_bytes(disk_used)}/{fmt_bytes(disk_total)}{RESET} "
        f"{YELLOW}{disk_pct:.0f}%{RESET}"
    )
    cpu_line = (
        f"{PURPLE}SYSTEM LOAD 1m{RESET}  {FG}{load_1m:.2f}{RESET} "
        f"{DIM}· CPU LIMIT {cpu_cores:.1f}c{RESET}"
    )
    if panel_width >= 94:
        resource_lines.append(ram_swap)
        resource_lines.append(disk_line + f"   {DIM}·{RESET}   " + cpu_line)
    else:
        resource_lines.extend([ram_swap, disk_line])

    if data["progress_present"]:
        state = f"{phase_color}{BOLD}{phase}{RESET}"
    else:
        state = f"{YELLOW}{BOLD}WAITING FOR BUILD PROGRESS{RESET}"
    progress_line = (
        f"{DIM}STATE{RESET}  {state}    "
        f"{FG}{percent:5.1f}%{RESET}    "
        f"{CYAN}{current:,} / {total:,}{RESET}    "
        f"{DIM}LEFT {remaining:,}{RESET}"
    )
    rate_line = (
        f"{DIM}RATE{RESET}  {GREEN}{rate_text}{RESET}     "
        f"{DIM}ETA{RESET}  {FG}{eta_text}{RESET}"
    )

    total_text = fmt_bytes(result["total"]) if result else "--"
    snapshot_line = (
        f"{DIM}TOTAL{RESET}  {FG}{total_text}{RESET}   "
        f"{CYAN}{data['size_delta']}{RESET}   {DIM}{scan_label}{RESET}"
    )

    output_lines = []
    if result and result["items"]:
        for size, name, is_dir in result["items"][:MAX_DIRS]:
            suffix = "/" if is_dir else ""
            name_color = BLUE if is_dir else FG
            output_lines.append(
                f"{GREEN}{fmt_bytes(size):>10}{RESET}   {name_color}{name}{suffix}{RESET}"
            )
    elif snap["error"]:
        output_lines.append(f"{RED}Size scan error: {snap['error']}{RESET}")
    else:
        waiting_text = "Size scan disabled" if SIZE_SCAN_SEC <= 0 else "No output snapshot yet"
        output_lines.append(f"{DIM}{waiting_text}{RESET}")

    shard_line = None
    if result:
        shard_text = f"{result['shard_count']} files · {fmt_bytes(result['shard_size'])}"
        if result["product_zip"]:
            product_text = f"{result['product_zip']} · {fmt_bytes(result['product_zip_size'])}"
        else:
            product_text = "no ZIP yet"
        if panel_width >= 94:
            shard_line = (
                f"{CYAN}SOONG SHARDS{RESET}  {FG}{shard_text}{RESET}   "
                f"{DIM}·{RESET}   {PURPLE}PRODUCT ZIP{RESET}  {FG}{product_text}{RESET}"
            )
        else:
            compact_zip = (
                f"{result['product_zip']} {fmt_bytes(result['product_zip_size'])}"
                if result["product_zip"] else "not built"
            )
            shard_line = (
                f"{CYAN}SHARDS{RESET}  {FG}{shard_text}{RESET}   "
                f"{DIM}·{RESET}   {PURPLE}ZIP{RESET}  {FG}{compact_zip}{RESET}"
            )

    process_lines = []
    for rss, state_char, pid, command in data["processes"][:MAX_PROCS]:
        state_color = YELLOW if state_char == "D" else GREEN
        process_lines.append(
            f"{GREEN}{fmt_bytes(rss):>10}{RESET}  {state_color}[{state_char}]{RESET}  "
            f"{FG}{command}{RESET}  {DIM}PID {pid}{RESET}"
        )
    if not process_lines:
        process_lines.append(f"{DIM}No large processes detected (RSS threshold: 20 MiB).{RESET}")

    top = make_panel_border(panel_width, "╭", "╮")
    bottom = make_panel_border(panel_width, "╰", "╯")
    title = make_box_row(center_text(f"{PURPLE}{BOLD}SYSTEM IS RUNNING{RESET}", inner), panel_width)
    divider = make_panel_border(panel_width)

    def assemble():
        rows = [
            top,
            title,
            divider,
            make_box_row(f"{PURPLE}{BOLD}01  /  BUILD STATUS{RESET}", panel_width),
            make_box_row(progress_line, panel_width),
            make_box_row(progress_bar(percent, max(8, inner - 2)), panel_width),
            make_box_row(rate_line, panel_width),
        ]
        rows.extend(make_box_row(line, panel_width) for line in resource_lines)
        rows.extend([
            divider,
            make_box_row(f"{PURPLE}{BOLD}02  /  ARTIFACT REGISTRY{RESET}", panel_width),
            make_box_row(snapshot_line, panel_width),
        ])
        rows.extend(make_box_row(line, panel_width) for line in output_lines)
        if shard_line:
            rows.append(make_box_row(shard_line, panel_width))
        rows.extend([
            divider,
            make_box_row(f"{PURPLE}{BOLD}03  /  RUNNING SERVICES{RESET}", panel_width),
        ])
        rows.extend(make_box_row(line, panel_width) for line in process_lines)
        rows.append(bottom)
        return rows

    # Fit the panel to the available vertical space. Process detail is the
    # first thing reduced, followed by extra output entries and optional detail.
    panel = assemble()
    while len(panel) > max_rows:
        if len(process_lines) > 1:
            process_lines.pop()
        elif len(output_lines) > 1:
            output_lines.pop()
        elif shard_line is not None:
            shard_line = None
        elif len(resource_lines) > 1:
            resource_lines.pop()
        else:
            break
        panel = assemble()

    # Very short terminal fallback: retain the core build status and resources.
    if len(panel) > max_rows:
        compact_rows = [
            top,
            title,
            divider,
            make_box_row(progress_line, panel_width),
            make_box_row(progress_bar(percent, max(8, inner - 2)), panel_width),
            make_box_row(ram_swap, panel_width),
            make_box_row(snapshot_line, panel_width),
            bottom,
        ]
        panel = compact_rows[:max_rows]
        if panel:
            panel[-1] = bottom

    return panel


def build_frame(data, terminal=None, now_mono=None):
    """Compose an inset outer frame around a centered inner dashboard.

    The outer frame carries SYSTEM INFO + date/uptime at the top and polling
    controls + the red heartbeat at the bottom. The build dashboard sits in a
    separate centered box inside it.
    """
    if terminal is None:
        terminal = shutil.get_terminal_size((110, 36))
    columns = max(24, terminal.columns)
    rows = max(10, terminal.lines)
    now_mono = time.monotonic() if now_mono is None else now_mono

    now = datetime.now(IST)
    uptime_seconds = 0
    try:
        with open("/proc/uptime", "r", encoding="ascii") as stream:
            uptime_seconds = int(float(stream.read().split()[0]))
    except (OSError, ValueError, IndexError):
        pass
    def short_duration(seconds):
        seconds = max(0, int(seconds))
        days, seconds = divmod(seconds, 86400)
        hours, seconds = divmod(seconds, 3600)
        minutes, _ = divmod(seconds, 60)
        if days:
            return f"{days}d {hours}h"
        if hours:
            return f"{hours}h {minutes:02d}m"
        if minutes:
            return f"{minutes}m"
        return f"{seconds}s"

    # Keep the full timestamp on roomy terminals and shorten it gracefully
    # before it competes with the fixed SYSTEM INFO label on smaller screens.
    left_header = f"{PURPLE}{BOLD}SYSTEM INFO{RESET}"

    # Keep a deliberate margin around the whole composition. The frame grows
    # with the terminal, but never touches the terminal's outermost corners.
    horizontal_margin = max(2, min(12, round(columns * 0.08)))
    vertical_margin = max(1, min(4, round(rows * 0.08)))
    frame_width = max(20, columns - 2 * horizontal_margin)
    frame_height = max(8, rows - 2 * vertical_margin)
    frame_left = max(0, (columns - frame_width) // 2)
    frame_top = max(0, (rows - frame_height) // 2)
    inner_width = frame_width - 2
    if inner_width >= 88:
        header_text = now.strftime("%d %b %Y  %H:%M:%S IST").upper()
        uptime_label = f"UPTIME {fmt_duration(uptime_seconds)}"
    elif inner_width >= 48:
        header_text = now.strftime("%d %b  %H:%M:%S IST").upper()
        uptime_label = f"UP {short_duration(uptime_seconds)}"
    else:
        header_text = now.strftime("%H:%M").upper()
        uptime_label = f"UP {short_duration(uptime_seconds)}"
    right_header = f"{FG}{header_text}{RESET}  {DIM}·  {RESET}{CYAN}{uptime_label}{RESET}"

    def outer_border(left, right):
        return f"{BORDER}{left}{'─' * max(0, frame_width - 2)}{right}{RESET}"

    def outer_content(left_text="", right_text="", right_priority=False):
        """One inset-frame row with independently aligned left/right text."""
        available = inner_width
        if right_priority:
            # Reserve the right edge first so LIVE never disappears behind a
            # long polling description.
            right_limit = max(0, available - 4)
            right_text = clip_ansi(right_text, right_limit)
            right_w = visible_width(right_text)
            left_text = clip_ansi(left_text, max(0, available - right_w - 5))
            left_w = visible_width(left_text)
        else:
            left_text = clip_ansi(left_text, max(0, available - 4))
            left_w = visible_width(left_text)
            right_text = clip_ansi(right_text, max(0, available - left_w - 5))
            right_w = visible_width(right_text)
        gap = max(1, available - left_w - right_w - 4)
        body = "  " + left_text + (" " * gap) + right_text + "  "
        body_width = visible_width(body)
        if body_width < available:
            body += " " * (available - body_width)
        elif body_width > available:
            body = clip_ansi(body, available)
        return f"{BORDER}│{RESET}{body}{BORDER}│{RESET}"

    def outer_centered(content):
        content = clip_ansi(content, max(0, inner_width - 2))
        used = visible_width(content)
        left_pad = max(0, (inner_width - used) // 2)
        body = (" " * left_pad) + content
        body += " " * max(0, inner_width - visible_width(body))
        return f"{BORDER}│{RESET}{body}{BORDER}│{RESET}"

    # Header / footer occupy fixed rows; all remaining vertical space belongs
    # to the centered inner dashboard.
    empty_outer_row = outer_content()
    frame = [empty_outer_row] * frame_height
    frame[0] = outer_border("╭", "╮")
    frame[-1] = outer_border("╰", "╯")
    frame[1] = outer_content(left_header, right_header)
    underline = f"{BLUE}{'─' * 12}{RESET}"
    frame[2] = outer_content(underline) if frame_height > 5 else frame[1]
    frame[-3] = outer_content()

    scan_text = "OFF" if SIZE_SCAN_SEC <= 0 else f"{SIZE_SCAN_SEC:g}s"
    proc_text = "OFF" if PROC_SCAN_SEC <= 0 else f"{PROC_SCAN_SEC:g}s"
    if inner_width < 40:
        footer_label = f"POLL {REFRESH_SEC:g}s  ·  SCAN  ·  EXIT"
    elif inner_width < 60:
        footer_label = f"POLL {REFRESH_SEC:g}s  ·  SCAN {scan_text}  ·  EXIT"
    elif inner_width < 88:
        footer_label = (
            f"POLL {REFRESH_SEC:g}s  ·  SIZE {scan_text}  ·  "
            f"PROC {proc_text}  ·  EXIT"
        )
    else:
        footer_label = (
            f"POLL {REFRESH_SEC:g}s  ·  SIZE SCAN {scan_text}  ·  "
            f"PROCESS SCAN {proc_text}  ·  CTRL+C TO EXIT"
        )
    footer_left = f"{DIM}{footer_label}{RESET}"
    pulse = RED if int(now_mono) % 2 == 0 else RED_DIM
    footer_right = f"{pulse}{BOLD}●{RESET}  {RED}{BOLD}LIVE{RESET}"
    frame[-2] = outer_content(footer_left, footer_right, right_priority=True)

    # Leave breathing room between the outer frame and the inner dashboard.
    body_start = 3
    body_end = frame_height - 3
    body_height = max(1, body_end - body_start)
    panel_width = min(108, max(24, frame_width - 10))
    panel_width = min(panel_width, max(20, inner_width - 2))
    panel = build_panel(data, panel_width, body_height, now_mono)

    panel_top = body_start + max(0, (body_height - len(panel)) // 2)
    for index, panel_line in enumerate(panel):
        row = panel_top + index
        if body_start <= row < body_end:
            # outer_centered already performs horizontal centering. Passing a
            # pre-padded row here would shift the panel to the right twice.
            frame[row] = outer_centered(panel_line)

    # Place the complete inset frame in the center of the terminal canvas.
    canvas = [""] * rows
    for index, line in enumerate(frame):
        row = frame_top + index
        if 0 <= row < rows:
            canvas[row] = (" " * frame_left) + line
    return canvas


class DifferentialTerminal:
    """Update changed screen rows only; avoid per-second full-screen repaint."""
    def __init__(self):
        self.previous = []
        self.width = None
        self.height = None

    def draw(self, frame, terminal=None):
        terminal = terminal or shutil.get_terminal_size((110, 36))
        resized = self.width != terminal.columns or self.height != terminal.lines
        if resized:
            # Redraw row-by-row instead of clearing the whole screen first.
            # This avoids the visible blank flash on startup and terminal resize.
            self.previous = []
            self.width, self.height = terminal.columns, terminal.lines

        chunks = []
        for index, line in enumerate(frame):
            if index >= len(self.previous) or line != self.previous[index]:
                chunks.append(f"\033[{index + 1};1H{line}\033[K")

        for index in range(len(frame), len(self.previous)):
            chunks.append(f"\033[{index + 1};1H\033[2K")

        if chunks:
            sys.stdout.write("".join(chunks))
            sys.stdout.flush()
        self.previous = list(frame)

def one_shot_report(data):
    _, data["device"] = detect_build()
    progress, present = read_progress(data["progress"])
    data["progress"] = progress
    data["progress_present"] = present
    data["memory"] = get_memory()
    data["cpu"] = get_cpu_load()
    data["disk"] = get_disk(OUT if os.path.exists(OUT) else "/")
    data["processes"] = top_processes()
    if os.environ.get("HUD_ONCE_SCAN", "0") == "1":
        try:
            result = scan_output(data["device"])
            data["scan"] = {
                "running": False, "last_finished": time.monotonic(), "version": 1,
                "result": result, "error": ""
            }
        except Exception as exc:
            data["scan"]["error"] = str(exc)
    terminal = shutil.get_terminal_size((110, 36))
    panel_width = min(108, max(36, terminal.columns - 8))
    panel = build_panel(data, panel_width, 40, time.monotonic())
    sys.stdout.write("\n".join(panel) + "\n")


def handle_shutdown(_signum, _frame):
    # Convert SIGTERM into normal Python unwinding so the terminal state is restored.
    raise KeyboardInterrupt


def main():
    if IS_TTY:
        signal.signal(signal.SIGTERM, handle_shutdown)
        if hasattr(signal, "SIGHUP"):
            signal.signal(signal.SIGHUP, handle_shutdown)

    data = {
        "device": "",
        "progress": (0, 0),
        "progress_present": False,
        "memory": (0, 0, 0, 0, "HOST", "HOST"),
        "cpu": (0.0, CPU_CORES),
        "disk": (0, 0),
        "processes": [],
        "size_delta": "--",
        "baseline": {"phase": "", "started": time.monotonic(), "current": 0, "total": 0},
        "scan": {"running": False, "last_finished": 0.0, "version": 0, "result": None, "error": ""},
    }

    if not IS_TTY:
        one_shot_report(data)
        return

    launch_time = time.monotonic()
    last_progress = 0.0
    last_memory = 0.0
    last_processes = 0.0
    last_label = 0.0
    last_scan_version = -1
    previous_size = None
    previous_size_time = 0.0
    _, data["device"] = detect_build()
    renderer = DifferentialTerminal()

    # Use the terminal's alternate screen, hide the cursor, and disable wrap
    # while drawing exact-width full-screen border rows.
    sys.stdout.write("\033[?1049h\033[?25l\033[?7l")
    sys.stdout.flush()

    try:
        while True:
            started = time.monotonic()

            if started - last_label >= LABEL_SCAN_SEC:
                _, data["device"] = detect_build()
                last_label = started

            if started - last_progress >= 1.0:
                progress, present = read_progress(data["progress"])
                data["progress"] = progress
                data["progress_present"] = present
                last_progress = started

            if started - last_memory >= MEM_SCAN_SEC:
                data["memory"] = get_memory()
                data["cpu"] = get_cpu_load()
                data["disk"] = get_disk(OUT if os.path.exists(OUT) else "/")
                last_memory = started

            if PROC_SCAN_SEC > 0 and started - last_processes >= PROC_SCAN_SEC:
                data["processes"] = top_processes()
                last_processes = started

            request_size_scan(data["device"], started, launch_time)
            with scan_lock:
                data["scan"] = dict(scan_state)

            if data["scan"]["version"] != last_scan_version:
                result = data["scan"]["result"]
                if result is not None:
                    finished = data["scan"]["last_finished"]
                    if previous_size is not None and finished > previous_size_time:
                        change = result["total"] - previous_size
                        elapsed = finished - previous_size_time
                        sign = "+" if change >= 0 else "−"
                        data["size_delta"] = f"{sign}{fmt_bytes(abs(change))} / {elapsed:.0f}s"
                    previous_size = result["total"]
                    previous_size_time = finished
                last_scan_version = data["scan"]["version"]

            terminal = shutil.get_terminal_size((110, 36))
            renderer.draw(build_frame(data, terminal=terminal), terminal=terminal)
            elapsed = time.monotonic() - started
            time.sleep(max(0.05, REFRESH_SEC - elapsed))

    except KeyboardInterrupt:
        pass
    finally:
        # Cancel a potentially expensive recursive scan before restoring the TTY.
        scan_stop.set()
        if scan_thread is not None and scan_thread.is_alive():
            scan_thread.join(timeout=1.0)
        # Restore terminal state even after Ctrl+C or an unexpected exception.
        try:
            sys.stdout.write("\033[0m\033[?7h\033[?25h\033[?1049l")
            sys.stdout.flush()
        except (OSError, BrokenPipeError):
            pass


if __name__ == "__main__":
    main()
