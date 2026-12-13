#!/usr/bin/env bash
# scope: all
# Magic Portrait (subject cutout in a shape on the lock screen that expands on unlock) from Project
# Clover's Android 16 GMS (com.google.android.apps.magicportrait). The app is self contained (own
# segmentation models, own Filament, own wallpaper service). It is fetched at build time (45 MB, not
# kept in this repo), minSdkVersion lowered to 34, platform-signed, and installed in /product (the
# /system_ext partition is nearly full). Like fix 80; idempotent.
set -euo pipefail
cd "${SRC:?SRC must be set to the source tree}"
G=vendor/gms
[[ -f "$G/common/Android.bp" && -f "$G/common/common-vendor.mk" ]] || { echo "[fix81] $G layout not found, skipping"; exit 0; }
REV=5cc5b732719433c809a085a77fd27ca87b9c0652
URL="${MAGICPORTRAIT_URL:-https://gitlab.com/thecloverproject/vendor_gms_16-qpr1/-/raw/$REV/common/proprietary/system_ext/priv-app/MagicPortraitWallpapers/MagicPortraitWallpapers.apk}"
REL=common/proprietary/product/priv-app/MagicPortraitWallpapers/MagicPortraitWallpapers.apk
mkdir -p "$(dirname "$G/$REL")"
TMP="$(mktemp)"
curl -fsSL --retry 4 --retry-delay 5 -o "$TMP" "$URL" || { echo "::error::[fix81] download failed: $URL"; exit 1; }
SZ=$(stat -c %s "$TMP")
EXPECTED_SIZE=45541398
EXPECTED_SHA256=66049f31fb6930fc8bbc694dcbafe42c3601498220c48793bf785f7cbc4e7710

[[ "$SZ" == "$EXPECTED_SIZE" ]] || {
    echo "::error::[fix81] unexpected APK size $SZ (expected $EXPECTED_SIZE)"
    exit 1
}

echo "$EXPECTED_SHA256  $TMP" | sha256sum -c -

python3 -I - "$TMP" "$G/$REL" "$G/common/Android.bp" "$G/common/common-vendor.mk" <<'PY'
import sys, struct, zipfile, re, os, hashlib
src, dst, bp, mk = sys.argv[1:5]
zin = zipfile.ZipFile(src)
man = bytearray(zin.read('AndroidManifest.xml'))
if hashlib.sha256(man).hexdigest() != '54c821ba1a0dafdfd7fcdb9a83deec2df8a6e0093123c317fce3163810981990':
    sys.exit('::error::[fix81] manifest differs from the analysed one, refusing')
t,hs,size,n,sc,fl,ss,st = struct.unpack('<HHIIIIII', man[8:36])
offs = struct.unpack('<%dI' % n, man[36:36+4*n]); base = 8+ss
S = []
for o in offs:
    p = base+o; l = struct.unpack('<H', man[p:p+2])[0]
    S.append(bytes(man[p+2:p+2+l*2]).decode('utf-16-le', 'ignore'))
pos = 8+size; done = False
while pos < len(man):
    t,hs,sz = struct.unpack('<HHI', man[pos:pos+8])
    if t == 0x102 and S[struct.unpack('<i', man[pos+20:pos+24])[0]] == 'uses-sdk':
        cnt = struct.unpack('<H', man[pos+28:pos+30])[0]; ab = pos+36
        for i in range(cnt):
            nm = struct.unpack('<i', man[ab+i*20+4:ab+i*20+8])[0]
            if S[nm] == 'minSdkVersion':
                man[ab+i*20+16:ab+i*20+20] = struct.pack('<i', 34); done = True
    pos += sz
assert done, 'minSdkVersion not found'
# The A14 wallpaper picker (CreativeCategoryFetcher) lists every service that answers this action and crashes
# (Uri.parse(null)) on Magic Portrait's A16-style entry, taking the picker down. Same-length rename in the string
# pool so the picker no longer discovers it; the app is reached through the launcher instead.
ACT = 'com.google.android.apps.wallpaper.action.WALLPAPER_CREATION'
ai = [i for i, v in enumerate(S) if v == ACT]
assert ai, 'WALLPAPER_CREATION action not found'
for i in ai:
    p = base + offs[i] + 2 + 2*(len(ACT)-1)
    assert man[p:p+2] == 'N'.encode('utf-16-le')
    man[p:p+2] = 'X'.encode('utf-16-le')
tmp = dst + '.tmp'
with zipfile.ZipFile(tmp, 'w') as zout:
    for it in zin.infolist():
        if it.filename.startswith('META-INF/') and re.search(r'\.(RSA|DSA|EC|SF)$|MANIFEST\.MF$', it.filename):
            continue
        data = bytes(man) if it.filename == 'AndroidManifest.xml' else zin.read(it.filename)
        zi = zipfile.ZipInfo(it.filename, it.date_time); zi.compress_type = it.compress_type
        zi.external_attr = it.external_attr
        zout.writestr(zi, data)
os.replace(tmp, dst)
print('[fix81] installed Magic Portrait (minSdk 34) ->', dst)

s = open(bp).read()
if 'name: "MagicPortraitWallpapers"' not in s:
    s = s.rstrip('\n') + '''

android_app_import {
\tname: "MagicPortraitWallpapers",
\towner: "gms",
\tapk: "proprietary/product/priv-app/MagicPortraitWallpapers/MagicPortraitWallpapers.apk",
\tcertificate: "platform",
\tdex_preopt: {
\t\tenabled: false,
\t},
\tprivileged: true,
\tproduct_specific: true,
}
'''
    open(bp, 'w').write(s); print('[fix81] Android.bp: MagicPortraitWallpapers added')

xml = os.path.join(os.path.dirname(mk), 'proprietary/product/etc/permissions/privapp-permissions-magicportrait.xml')
os.makedirs(os.path.dirname(xml), exist_ok=True)
open(xml, 'w').write('''<?xml version="1.0" encoding="utf-8"?>
<permissions>
    <privapp-permissions package="com.google.android.apps.magicportrait">
        <permission name="android.permission.MANAGE_WALLPAPER_EFFECTS_GENERATION" />
        <permission name="android.permission.ACCESS_SMARTSPACE" />
        <permission name="android.permission.AMBIENT_WALLPAPER" />
        <permission name="android.permission.SUBSCRIBE_TO_KEYGUARD_LOCKED_STATE" />
        <permission name="android.permission.WRITE_SECURE_SETTINGS" />
        <permission name="android.permission.READ_WALLPAPER_INTERNAL" />
    </privapp-permissions>
</permissions>
''')
m = open(mk).read()
if 'MagicPortraitWallpapers' not in m:
    m = m.rstrip('\n') + '''

# Magic Portrait (fix 81)
PRODUCT_PACKAGES += MagicPortraitWallpapers
PRODUCT_COPY_FILES += \\
    vendor/gms/common/proprietary/product/etc/permissions/privapp-permissions-magicportrait.xml:$(TARGET_COPY_OUT_PRODUCT)/etc/permissions/privapp-permissions-magicportrait.xml
'''
    open(mk, 'w').write(m); print('[fix81] common-vendor.mk: packages + permissions added')
PY
rm -f "$TMP"

ZA="$(ls prebuilts/build-tools/linux-x86/bin/zipalign 2>/dev/null || command -v zipalign || true)"
if [[ -n "$ZA" ]]; then
  "$ZA" -p -f 4 "$G/$REL" "$G/$REL.al" && mv "$G/$REL.al" "$G/$REL" && echo "[fix81] zipalign done"
fi
