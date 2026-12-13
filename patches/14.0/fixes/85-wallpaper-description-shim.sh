#!/usr/bin/env bash
# scope: all
# Magic Portrait (built for Android 16) uses android.app.wallpaper.WallpaperDescription / WallpaperInstance and two
# WallpaperManager methods that only exist on A16. Without the classes the app dies at startup
# (NoClassDefFoundError / VerifyError). This adds minimal hidden shims to frameworks/base:
#   - android.app.wallpaper.WallpaperDescription (+ Builder), WallpaperInstance
#   - WallpaperManager.setWallpaperComponentWithDescription(desc, which) -> setWallpaperComponentWithFlags(component, which)
#   - WallpaperManager.getWallpaperInstance(which)                      -> instance built from getWallpaperInfo(which)
# Idempotent.
set -euo pipefail
cd "${SRC:?SRC must be set to the source tree}"
FW=frameworks/base/core/java/android
[[ -f $FW/app/WallpaperManager.java ]] || { echo "[fix85] WallpaperManager.java missing, skipping"; exit 0; }
mkdir -p $FW/app/wallpaper

cat > $FW/app/wallpaper/WallpaperDescription.java <<'EOF'
package android.app.wallpaper;

import android.content.ComponentName;
import android.net.Uri;
import android.os.Parcel;
import android.os.Parcelable;
import android.os.PersistableBundle;

/**
 * Minimal backport shim of the Android 16 class.
 * @hide
 */
public final class WallpaperDescription implements Parcelable {
    private final ComponentName mComponent;
    private final String mId;
    private final Uri mThumbnail;
    private final PersistableBundle mContent;

    private WallpaperDescription(ComponentName component, String id, Uri thumbnail, PersistableBundle content) {
        mComponent = component;
        mId = id;
        mThumbnail = thumbnail;
        mContent = content != null ? content : new PersistableBundle();
    }

    public ComponentName getComponent() { return mComponent; }
    public String getId() { return mId; }
    public Uri getThumbnail() { return mThumbnail; }
    public PersistableBundle getContent() { return mContent; }

    public Builder toBuilder() {
        return new Builder().setComponent(mComponent).setId(mId).setThumbnail(mThumbnail).setContent(mContent);
    }

    /** @hide */
    public static final class Builder {
        private ComponentName mComponent;
        private String mId;
        private Uri mThumbnail;
        private PersistableBundle mContent;

        public Builder() {}
        public Builder setComponent(ComponentName component) { mComponent = component; return this; }
        public Builder setId(String id) { mId = id; return this; }
        public Builder setThumbnail(Uri thumbnail) { mThumbnail = thumbnail; return this; }
        public Builder setContent(PersistableBundle content) { mContent = content; return this; }
        public WallpaperDescription build() {
            return new WallpaperDescription(mComponent, mId, mThumbnail, mContent);
        }
    }

    @Override
    public int describeContents() { return 0; }

    @Override
    public void writeToParcel(Parcel dest, int flags) {
        dest.writeTypedObject(mComponent, flags);
        dest.writeString(mId);
        dest.writeTypedObject(mThumbnail, flags);
        dest.writeTypedObject(mContent, flags);
    }

    public static final Creator<WallpaperDescription> CREATOR = new Creator<WallpaperDescription>() {
        @Override
        public WallpaperDescription createFromParcel(Parcel in) {
            return new WallpaperDescription(
                    in.readTypedObject(ComponentName.CREATOR), in.readString(),
                    in.readTypedObject(Uri.CREATOR), in.readTypedObject(PersistableBundle.CREATOR));
        }
        @Override
        public WallpaperDescription[] newArray(int size) { return new WallpaperDescription[size]; }
    };
}
EOF

cat > $FW/app/wallpaper/WallpaperInstance.java <<'EOF'
package android.app.wallpaper;

import android.app.WallpaperInfo;

/**
 * Minimal backport shim of the Android 16 class.
 * @hide
 */
public final class WallpaperInstance {
    private final WallpaperInfo mInfo;
    private final WallpaperDescription mDescription;

    public WallpaperInstance(WallpaperInfo info, WallpaperDescription description) {
        mInfo = info;
        mDescription = description;
    }

    public WallpaperInfo getInfo() { return mInfo; }
    public WallpaperDescription getDescription() { return mDescription; }
}
EOF

python3 -I - "$FW/app/WallpaperManager.java" <<'PY'
import sys
f = sys.argv[1]
s = open(f).read()
if 'setWallpaperComponentWithDescription' in s:
    print('[fix85] WallpaperManager already patched'); sys.exit(0)
imp = 'import android.app.wallpaper.WallpaperDescription;\nimport android.app.wallpaper.WallpaperInstance;\n'
anchor = 'import android.annotation.NonNull;'
assert anchor in s, 'import anchor missing'
s = s.replace(anchor, imp + anchor, 1)
add = '''
    /**
     * Backport shim (Android 16 API).
     * @hide
     */
    public boolean setWallpaperComponentWithDescription(@NonNull WallpaperDescription description,
            @SetWallpaperFlags int which) {
        if (description == null || description.getComponent() == null) return false;
        return setWallpaperComponentWithFlags(description.getComponent(), which);
    }

    /**
     * Backport shim (Android 16 API).
     * @hide
     */
    public WallpaperInstance getWallpaperInstance(@SetWallpaperFlags int which) {
        WallpaperInfo info = getWallpaperInfo(which);
        WallpaperDescription description = info == null ? null
                : new WallpaperDescription.Builder().setComponent(info.getComponent()).build();
        return new WallpaperInstance(info, description);
    }
'''
i = s.rstrip().rfind('}')
s = s[:i] + add.lstrip('\n') + '}\n'
open(f, 'w').write(s)
print('[fix85] shims added')
PY
