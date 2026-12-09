#!/usr/bin/env bash
# scope: all
# Magic Portrait's Compose theme (PlatformTheme) reads six Material colors that exist only on Android 15+:
#   com.android.internal.R.color.system_inverse_{surface,on_surface,primary}_{light,dark}
# On A14 that is NoSuchFieldError at startup. Define them (A15 default values) in framework-res and export them to
# com.android.internal.R via java-symbol. Idempotent.
set -euo pipefail
cd "${SRC:?SRC must be set to the source tree}"
R=frameworks/base/core/res/res/values
[[ -f $R/colors.xml && -f $R/symbols.xml ]] || { echo "[fix86] framework-res values missing, skipping"; exit 0; }
python3 -I - "$R/colors.xml" "$R/symbols.xml" <<'PY'
import sys
colors, symbols = sys.argv[1:3]
C = [('system_inverse_on_surface_light', '#F1F0F7'), ('system_inverse_primary_light', '#B0C6FF'),
     ('system_inverse_surface_light', '#2F3036'), ('system_inverse_on_surface_dark', '#2F3036'),
     ('system_inverse_primary_dark', '#475D92'), ('system_inverse_surface_dark', '#E2E2E9')]
s = open(colors).read()
if 'system_inverse_surface_dark' not in s:
    add = ''.join('    <color name="%s">%s</color>\n' % c for c in C)
    i = s.rindex('</resources>')
    s = s[:i] + '\n    <!-- Backported from Android 15 (needed by Magic Portrait). -->\n' + add + s[i:]
    open(colors, 'w').write(s); print('[fix86] colors added')
t = open(symbols).read()
if 'system_inverse_surface_dark' not in t:
    add = ''.join('  <java-symbol type="color" name="%s" />\n' % n for n, _ in C)
    i = t.rindex('</resources>')
    t = t[:i] + add + t[i:]
    open(symbols, 'w').write(t); print('[fix86] java-symbols added')
PY
