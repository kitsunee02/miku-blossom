#!/usr/bin/env bash
# scope: all
# Cinematic wallpaper on blossom: the Android 14 WallpaperEffect (versionName 14) crashes the PowerVR
# shader compiler (SIGSEGV in libusc.so via glCompileShader from Filament). The Android 16 build
# (versionName 16, Clover's copy, assets/WallpaperEffect-16.apk) works on this GPU, and uses only one
# Android 16 platform class (WallpaperDescription), so it is shipped here with minSdkVersion lowered to
# 34 and signed with the platform key (the edit breaks Google's signature). Idempotent; soft on layout.
set -euo pipefail
cd "${SRC:?SRC must be set to the source tree}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SRCAPK="$HERE/../../../assets/WallpaperEffect-16.apk"
APKREL=common/proprietary/product/priv-app/WallpaperEffect/WallpaperEffect.apk
G=vendor/gms
[[ -f "$G/$APKREL" && -f "$G/common/Android.bp" ]] || { echo "[fix80] $G layout not found, skipping"; exit 0; }
[[ -f "$SRCAPK" ]] || { echo "::error::[fix80] $SRCAPK missing"; exit 1; }

python3 -I - "$SRCAPK" "$G/$APKREL" "$G/common/Android.bp" <<'PY'
import sys, struct, zipfile, re, shutil, os
src, dst, bp = sys.argv[1:4]
zin = zipfile.ZipFile(src)
man = bytearray(zin.read('AndroidManifest.xml'))
# binary XML: find <uses-sdk> minSdkVersion and set it to 34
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
            continue                      # old signature, Soong re-signs
        data = bytes(man) if it.filename == 'AndroidManifest.xml' else zin.read(it.filename)
        zi = zipfile.ZipInfo(it.filename, it.date_time); zi.compress_type = it.compress_type
        zi.external_attr = it.external_attr
        zout.writestr(zi, data)
os.replace(tmp, dst)
print('[fix80] installed Android 16 WallpaperEffect with minSdk 34 ->', dst)

# Soong: sign with the platform key instead of keeping Google's (now invalid) signature
s = open(bp).read()
m = re.search(r'android_app_import \{\n\tname: "WallpaperEffect",.*?\n\}\n', s, re.S)
assert m, 'WallpaperEffect block not found in Android.bp'
blk = m.group(0)
if 'certificate: "platform"' not in blk:
    # preprocessed implies presigned and excludes certificate, so drop both and let Soong sign it
    nb = re.sub(r'\tpreprocessed: true,\n', '', blk).replace('presigned: true,', 'certificate: "platform",')
    assert nb != blk and 'certificate: "platform"' in nb, 'presigned: true not found in WallpaperEffect block'
    s = s.replace(blk, nb); open(bp, 'w').write(s)
    print('[fix80] Android.bp: WallpaperEffect certificate "platform"')
PY

# align the repacked apk (native libs must stay page aligned); tool comes with the tree
ZA="$(ls prebuilts/build-tools/linux-x86/bin/zipalign 2>/dev/null || command -v zipalign || true)"
if [[ -n "$ZA" ]]; then
  "$ZA" -p -f 4 "$G/$APKREL" "$G/$APKREL.al" && mv "$G/$APKREL.al" "$G/$APKREL" && echo "[fix80] zipalign done"
else
  echo "[fix80] zipalign not found; Soong aligns during signing"
fi
