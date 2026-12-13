#!/usr/bin/env bash
# scope: all
# Official-style OTA: env.sh sets IS_OFFICIAL=true, which makes vendor/aosp ship the Updates app and
# set net.pixelos.version=fourteen (signing keys are not affected). The app's feed URL is hardcoded to
# PixelOS' official_devices repo; point it at the Fox Relay feed instead:
#   https://raw.githubusercontent.com/fox-relay/ota-hub/main/pixelos/<net.pixelos.version>/<ro.custom.device>.json
# i.e. pixelos/fourteen/blossom.json. Override with OTA_FEED_URL (keep the two %s). Idempotent.
set -euo pipefail
cd "${SRC:?SRC must be set to the source tree}"
F=packages/apps/Updates/app/src/main/java/net/pixelos/ota/misc/Constants.java
[[ -f "$F" ]] || { echo "[fix84] $F missing, skipping"; exit 0; }
URL="${OTA_FEED_URL:-https://raw.githubusercontent.com/fox-relay/ota-hub/main/pixelos/%s/%s.json}"
python3 -I - "$F" "$URL" <<'PY'
import re, sys
f, url = sys.argv[1:3]
s = open(f).read()
pat = re.compile(r'(static final String OTA_URL = )"[^"]*";')
if not pat.search(s): sys.exit('::error::[fix84] OTA_URL not found in Constants.java')
n = pat.sub(lambda m: m.group(1) + '"' + url + '";', s, count=1)
if n != s:
    open(f, 'w').write(n); print('[fix84] Updater feed ->', url)
else:
    print('[fix84] already set')
PY
