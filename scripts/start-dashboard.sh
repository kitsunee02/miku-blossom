#!/usr/bin/env bash
# Read-only system dashboard on the runner's Tailscale address. First choice: the static Rust sys-hud (ttyd, read-only).
# Fallback: btop on top with disk/swap/memory details below, in the browser via ttyd + tmux. on the runner's Tailscale interface only.
# Started when debug_terminal=true. Never fails the job. Open http://<tailscale-ip>:61208 from a device on the tailnet
# (the tailnet ACL must allow your user to reach tag:ci on tcp/61208).
set -uo pipefail
PORT="${DASHBOARD_PORT:-61208}"
log() { echo "[dashboard] $*"; }
IP="$(tailscale ip -4 2>/dev/null | head -1)"
[[ -n "$IP" ]] || { log "no Tailscale address; not starting the dashboard."; exit 0; }
bash "$(dirname "$0")/hud-setup.sh" || true   # `hud` command + web view on port 61209
# --- 1) sys-hud (static Rust monitor, read-only in the browser through ttyd) ---
try_syshud() {
  [[ -x /usr/local/bin/sys-hud && -x /usr/local/libexec/sys-hud ]] || return 1
  command -v ttyd >/dev/null 2>&1 || return 1
  local RO=() pid i
  ttyd --help 2>&1 | grep -q -- '--writable' || RO=(-R)   # ttyd >= 1.7 is read-only unless -W
  export LANG=C.UTF-8 TERM=xterm-256color ROM_ROOT="${ROM_ROOT:-/home/runner/rom}" SYSHUD_FPS="${SYSHUD_FPS:-8}"
  setsid nohup nice -n 10 ttyd -i tailscale0 -p "$PORT" "${RO[@]}" -t fontSize=14 \
    -t 'fontFamily=JetBrainsMono Nerd Font, FiraCode Nerd Font, monospace' /usr/local/bin/sys-hud >/tmp/ttyd-syshud.log 2>&1 &
  pid=$!
  echo 1000 | sudo tee "/proc/$pid/oom_score_adj" >/dev/null 2>&1 || true
  for i in $(seq 1 20); do
    curl -fsS -o /dev/null --max-time 3 "http://$IP:$PORT/" 2>/dev/null && return 0
    sleep 2
  done
  kill "$pid" 2>/dev/null || true
  tail -n 5 /tmp/ttyd-syshud.log 2>/dev/null
  return 1
}
if try_syshud; then
  log "dashboard ready (sys-hud): http://$IP:$PORT"
  [[ -n "${GITHUB_STEP_SUMMARY:-}" ]] && echo "### Dashboard: http://$IP:$PORT (Tailscale only, sys-hud)" >> "$GITHUB_STEP_SUMMARY"
  exit 0
fi
log "sys-hud did not come up; falling back to btop."

# --- 2) fallback: btop + disk pane through ttyd/tmux ---
if ! command -v ttyd >/dev/null 2>&1 || ! command -v btop >/dev/null 2>&1 || ! command -v tmux >/dev/null 2>&1; then
  sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -qq --no-install-recommends -o Acquire::Retries=3 ttyd btop tmux >/dev/null 2>&1 \
    || { sudo apt-get update -qq >/dev/null 2>&1; sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -qq --no-install-recommends ttyd btop tmux >/dev/null 2>&1; }
fi
command -v ttyd >/dev/null 2>&1 && command -v btop >/dev/null 2>&1 && command -v tmux >/dev/null 2>&1 || { log "could not install ttyd/btop/tmux; skipping."; exit 0; }
# ttyd >= 1.7 is read-only unless -W is given; older versions need -R.
RO=(); ttyd --help 2>&1 | grep -q -- '--writable' || RO=(-R)
export LANG=C.UTF-8 TERM=xterm-256color
tmux -L dash kill-server >/dev/null 2>&1 || true
tmux -L dash -f /dev/null new-session -d -s dash -x 200 -y 60 "btop --utf-force" \
  && tmux -L dash set-option -t dash status off \
  && tmux -L dash split-window -v -l 14 -t dash "watch -t -n 5 'df -hT / /mnt /home/runner/rom 2>/dev/null | cut -c1-120; echo; swapon --show; echo; free -h'" \
  && tmux -L dash select-pane -t dash:0.0
setsid nohup nice -n 10 ttyd -i tailscale0 -p "$PORT" "${RO[@]}" -t fontSize=14 \
  tmux -L dash attach -r -t dash >/tmp/ttyd.log 2>&1 &
pid=$!
echo 1000 | sudo tee "/proc/$pid/oom_score_adj" >/dev/null 2>&1 || true   # first to go if the kernel must kill something
for _ in $(seq 1 20); do
  if curl -fsS -o /dev/null --max-time 3 "http://$IP:$PORT/" 2>/dev/null; then
    log "dashboard ready (btop, read-only): http://$IP:$PORT"
    [[ -n "${GITHUB_STEP_SUMMARY:-}" ]] && echo "### Dashboard: http://$IP:$PORT (Tailscale only)" >> "$GITHUB_STEP_SUMMARY"
    exit 0
  fi
  sleep 2
done
log "ttyd did not answer on $IP:$PORT; last log lines:"; tail -n 5 /tmp/ttyd.log 2>/dev/null
exit 0
