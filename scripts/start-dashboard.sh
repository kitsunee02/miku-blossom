#!/usr/bin/env bash
# Read-only system dashboard on the runner's Tailscale address. First choice: a current Glances (pip, its own venv) web UI.
# Fallback: btop on top with disk/swap/memory details below, in the browser via ttyd + tmux. on the runner's Tailscale interface only.
# Started when debug_terminal=true. Never fails the job. Open http://<tailscale-ip>:61208 from a device on the tailnet
# (the tailnet ACL must allow your user to reach tag:ci on tcp/61208).
set -uo pipefail
PORT="${DASHBOARD_PORT:-61208}"
log() { echo "[dashboard] $*"; }
IP="$(tailscale ip -4 2>/dev/null | head -1)"
[[ -n "$IP" ]] || { log "no Tailscale address; not starting the dashboard."; exit 0; }
bash "$(dirname "$0")/hud-setup.sh" || true   # `hud` command + web view on port 61209
# --- 1) Glances (pip, current version: the Ubuntu 3.4 package renders a blank page) ---
try_glances() {
  local V=/tmp/glances-venv
  python3 -m venv "$V" >/dev/null 2>&1 || return 1
  "$V/bin/pip" install --quiet --disable-pip-version-check 'glances[web]' >/dev/null 2>&1 || return 1
  # Hide the wifi, alert and disk I/O panels. If this Glances rejects a plugin name it exits at
  # once, so start again with defaults rather than losing the dashboard.
  setsid nohup nice -n 10 "$V/bin/glances" -w -B "$IP" -p "$PORT" -t 3 --disable-plugin wifi,alert,diskio >/tmp/glances.log 2>&1 &
  GPID=$!
  sleep 4
  if ! kill -0 "$GPID" 2>/dev/null; then
    log "Glances rejected the plugin list; starting with defaults."
    setsid nohup nice -n 10 "$V/bin/glances" -w -B "$IP" -p "$PORT" -t 3 >/tmp/glances.log 2>&1 &
    GPID=$!
  fi
  echo 1000 | sudo tee "/proc/$GPID/oom_score_adj" >/dev/null 2>&1 || true
  local i html src ok
  for i in $(seq 1 25); do
    html="$(curl -fsS --max-time 3 "http://$IP:$PORT/" 2>/dev/null)" && [[ -n "$html" ]] && break
    sleep 2
  done
  [[ -n "${html:-}" ]] || return 1
  # The page is only usable if every script/stylesheet it references is served.
  ok=1
  while read -r src; do
    [[ -n "$src" ]] || continue
    [[ "$src" == http* ]] && continue
    curl -fsS -o /dev/null --max-time 5 "http://$IP:$PORT/${src#/}" 2>/dev/null || { log "missing asset $src"; ok=0; }
  done < <(grep -oE '(src|href)="[^"]+\.(js|css)[^"]*"' <<<"$html" | sed -E 's/^[a-z]+="//; s/"$//')
  [[ $ok == 1 ]]
}
if try_glances; then
  log "dashboard ready (Glances): http://$IP:$PORT"
  [[ -n "${GITHUB_STEP_SUMMARY:-}" ]] && echo "### Dashboard: http://$IP:$PORT (Tailscale only, Glances)" >> "$GITHUB_STEP_SUMMARY"
  exit 0
fi
log "Glances web UI did not come up cleanly; falling back to btop."
[[ -n "${GPID:-}" ]] && kill "$GPID" 2>/dev/null || true
tail -n 5 /tmp/glances.log 2>/dev/null || true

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
