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
import zlib
# Android 16 only class: the app check-casts to it on startup -> NoClassDefFoundError on A14. nop those casts.
DESC = b'Landroid/app/wallpaper/WallpaperDescription;'
_L = [1]*256
def _S(a, b, n):
    for x in range(a, b+1): _L[x] = n
_S(2,2,2);_S(3,3,3);_S(5,5,2);_S(6,6,3);_S(8,8,2);_S(9,9,3);_S(0x13,0x13,2);_S(0x14,0x14,3);_S(0x15,0x16,2);_S(0x17,0x17,3);_S(0x18,0x18,5)
_S(0x19,0x19,2);_S(0x1a,0x1a,2);_S(0x1b,0x1b,3);_S(0x1c,0x1c,2);_S(0x1f,0x20,2);_S(0x22,0x23,2);_S(0x24,0x26,3);_S(0x29,0x29,2);_S(0x2a,0x2b,3);_S(0x2c,0x2c,3)
_S(0x2d,0x3d,2);_S(0x44,0x6d,2);_S(0x6e,0x72,3);_S(0x74,0x78,3);_S(0x90,0xaf,2);_S(0xd0,0xe2,2);_S(0xfa,0xfa,4);_S(0xfb,0xfb,4);_S(0xfc,0xfc,3);_S(0xfd,0xfd,2);_S(0xfe,0xfe,2)
def patch_dex(data):
    """nop out every check-cast to WallpaperDescription (a class only Android 16 has). Returns (data, count)."""
    d = bytearray(data)
    u32 = lambda o: struct.unpack_from('<I', d, o)[0]
    u16 = lambda o: struct.unpack_from('<H', d, o)[0]
    def uleb(o):
        r = s = 0
        while True:
            b = d[o]; o += 1; r |= (b & 0x7f) << s; s += 7
            if not b & 0x80: return r, o
    ss, so, ts, to, cs, co = u32(56), u32(60), u32(64), u32(68), u32(96), u32(100)
    def string(i):
        o = u32(so+4*i); _, o = uleb(o); return bytes(d[o:d.index(b'\0', o)])
    tid = None
    for i in range(ts):
        if string(u32(to+4*i)) == DESC: tid = i; break
    if tid is None: return bytes(d), 0
    cnt = 0
    for c in range(cs):
        cd = u32(co+32*c+24)
        if not cd: continue
        sf, p = uleb(cd); ifl, p = uleb(p); dm, p = uleb(p); vm, p = uleb(p)
        for _ in range(sf+ifl): _, p = uleb(p); _, p = uleb(p)
        for k in range(dm+vm):
            _, p = uleb(p); _, p = uleb(p); cod, p = uleb(p)
            if not cod: continue
            n = u32(cod+12); base = cod+16; i = 0
            while i < n:
                w = u16(base+2*i); op = w & 255
                if op == 0 and w != 0:
                    if w == 0x100: i += u16(base+2*i+2)*2+4
                    elif w == 0x200: i += u16(base+2*i+2)*4+2
                    else: i += (u32(base+2*i+4)*u16(base+2*i+2)+1)//2+4
                    continue
                if op == 0x1f and u16(base+2*i+2) == tid:
                    struct.pack_into('<HH', d, base+2*i, 0, 0); cnt += 1
                i += _L[op]
            assert i == n, 'dex instruction walk misaligned'
    if cnt:
        d[12:32] = hashlib.sha1(bytes(d[32:])).digest()
        struct.pack_into('<I', d, 8, zlib.adler32(bytes(d[12:])) & 0xffffffff)
    return bytes(d), cnt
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
tmp = dst + '.tmp'
with zipfile.ZipFile(tmp, 'w') as zout:
    for it in zin.infolist():
        if it.filename.startswith('META-INF/') and re.search(r'\.(RSA|DSA|EC|SF)$|MANIFEST\.MF$', it.filename):
            continue
        data = bytes(man) if it.filename == 'AndroidManifest.xml' else zin.read(it.filename)
        if re.fullmatch(r'classes\d*\.dex', it.filename):
            data, nc = patch_dex(data); print('[fix81]', it.filename, 'check-casts neutralised:', nc)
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
