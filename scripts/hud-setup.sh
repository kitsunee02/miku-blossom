#!/usr/bin/env bash
# Installs the `hud` command (a build monitor) on the runner and serves the same screen in a browser
# on the runner's Tailscale address, port 61209 (read-only). Started by start-dashboard.sh when
# debug_terminal=true. Never fails the job.
#   SSH:     type `hud`
#   browser: http://<tailscale-ip>:61209   (the tailnet ACL must allow tcp/61209 to tag:ci)
set -uo pipefail
HUD_PORT="${HUD_PORT:-61209}"
log() { echo "[hud] $*"; }
HERE="$(cd "$(dirname "$0")" && pwd)"
IP="$(tailscale ip -4 2>/dev/null | head -1)"
[[ -f "$HERE/hud.py" ]] || { log "hud.py missing; skipping."; exit 0; }
sudo install -m 0644 "$HERE/hud.py" /usr/local/share/blossom-hud.py \
  && printf '%s\n' '#!/usr/bin/env bash' 'export LANG=C.UTF-8' 'exec watch -n 3 -c -t python3 /usr/local/share/blossom-hud.py' \
     | sudo tee /usr/local/bin/hud >/dev/null \
  && sudo chmod 0755 /usr/local/bin/hud \
  && log "installed: type 'hud' in the SSH terminal." \
  || { log "could not install the hud command."; exit 0; }
[[ -n "$IP" ]] || { log "no Tailscale address; not serving the web view."; exit 0; }
if ! command -v ttyd >/dev/null 2>&1; then
  sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -qq --no-install-recommends -o Acquire::Retries=3 ttyd >/dev/null 2>&1 \
    || { sudo apt-get update -qq >/dev/null 2>&1; sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -qq --no-install-recommends ttyd >/dev/null 2>&1; }
fi
command -v ttyd >/dev/null 2>&1 || { log "could not install ttyd; web view skipped."; exit 0; }
RO=(); ttyd --help 2>&1 | grep -q -- '--writable' || RO=(-R)   # ttyd >= 1.7 is read-only unless -W
export LANG=C.UTF-8 TERM=xterm-256color
setsid nohup nice -n 10 ttyd -i tailscale0 -p "$HUD_PORT" "${RO[@]}" -t fontSize=14 /usr/local/bin/hud >/tmp/ttyd-hud.log 2>&1 &
pid=$!
echo 1000 | sudo tee "/proc/$pid/oom_score_adj" >/dev/null 2>&1 || true
for _ in $(seq 1 20); do
  if curl -fsS -o /dev/null --max-time 3 "http://$IP:$HUD_PORT/" 2>/dev/null; then
    log "HUD ready: http://$IP:$HUD_PORT"
    [[ -n "${GITHUB_STEP_SUMMARY:-}" ]] && echo "### HUD: http://$IP:$HUD_PORT (Tailscale only, type \`hud\` over SSH)" >> "$GITHUB_STEP_SUMMARY"
    exit 0
  fi
  sleep 2
done
log "ttyd did not answer on $IP:$HUD_PORT; last log lines:"; tail -n 5 /tmp/ttyd-hud.log 2>/dev/null
exit 0
