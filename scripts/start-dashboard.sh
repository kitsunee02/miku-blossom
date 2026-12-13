#!/usr/bin/env bash
# Read-only system dashboard (Glances web UI) on the runner's Tailscale address only.
# Started when debug_terminal=true. Never fails the job. Open http://<tailscale-ip>:61208 from a device on the tailnet
# (the tailnet ACL must allow your user to reach tag:ci on tcp/61208).
set -uo pipefail
PORT="${DASHBOARD_PORT:-61208}"
log() { echo "[dashboard] $*"; }
IP="$(tailscale ip -4 2>/dev/null | head -1)"
[[ -n "$IP" ]] || { log "no Tailscale address; not starting the dashboard."; exit 0; }
if ! command -v glances >/dev/null 2>&1; then
  sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -qq --no-install-recommends -o Acquire::Retries=3 glances python3-bottle >/dev/null 2>&1 \
    || { sudo apt-get update -qq >/dev/null 2>&1; sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -qq --no-install-recommends glances python3-bottle >/dev/null 2>&1; } \
    || { python3 -m pip install --quiet --break-system-packages 'glances[web]' >/dev/null 2>&1 || true; }
fi
command -v glances >/dev/null 2>&1 || { log "could not install glances; skipping."; exit 0; }
setsid nohup nice -n 10 glances -w -B "$IP" -p "$PORT" -t 3 \
  --disable-plugin cloud,sensors,wifi,docker,ports,raid,smart,irq,folders,amps >/tmp/glances.log 2>&1 &
pid=$!
echo 1000 | sudo tee "/proc/$pid/oom_score_adj" >/dev/null 2>&1 || true   # first to go if the kernel must kill something
for _ in $(seq 1 20); do
  if curl -fsS -o /dev/null --max-time 3 "http://$IP:$PORT/" 2>/dev/null; then
    log "dashboard ready: http://$IP:$PORT"
    [[ -n "${GITHUB_STEP_SUMMARY:-}" ]] && echo "### Dashboard: http://$IP:$PORT (Tailscale only)" >> "$GITHUB_STEP_SUMMARY"
    exit 0
  fi
  sleep 2
done
log "glances did not answer on $IP:$PORT; last log lines:"; tail -n 5 /tmp/glances.log 2>/dev/null
exit 0
