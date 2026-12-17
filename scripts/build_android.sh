#!/bin/sh
set -e
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="${1:-$ROOT/../release/Baccus-v1.0-android-arm64.apk}"
TOOLS="${BACCUS_TOOLS:-$HOME/workspace/tools}"
JDK="$TOOLS/jdk"
PATH="$JDK/bin:$PATH"
export PATH
SDK="$TOOLS/android-sdk"
BT="${BACCUS_BUILD_TOOLS:-$(ls -d "$SDK"/build-tools/*/ | sort -V | tail -1)}"
BT="${BT%/}"
PLATFORM="${BACCUS_PLATFORM:-$(ls -d "$SDK"/platforms/android-*/ | sort -V | tail -1)}"
PLATFORM="${PLATFORM%/}"
ANDROID_JAR="$PLATFORM/android.jar"
ABI="${BACCUS_ABI:-arm64-v8a}"
ENGINE="${BACCUS_ENGINE_DIR:-$ROOT/../engine/android}"
SELFBUILT="${BACCUS_SELFBUILT_DIR:-$ROOT/../engine/android-selfbuilt}"
GV_AAR="${BACCUS_GECKOVIEW_AAR:-$SELFBUILT/geckoview-$ABI-162.0-baccus.aar}"
GV_POM="${BACCUS_GECKOVIEW_POM:-$SELFBUILT/geckoview-$ABI-162.0-baccus.pom}"
case "$ABI" in
    arm64-v8a) CLANG_TARGET="aarch64-linux-android26"; ABI_NAME="arm64" ;;
    armeabi-v7a) CLANG_TARGET="armv7a-linux-androideabi26"; ABI_NAME="arm" ;;
    x86_64) CLANG_TARGET="x86_64-linux-android26"; ABI_NAME="x86_64" ;;
    x86) CLANG_TARGET="i686-linux-android26"; ABI_NAME="x86" ;;
    *) echo "unsupported ABI: $ABI" >&2; exit 1 ;;
esac
if [ ! -f "$GV_AAR" ] || [ ! -f "$GV_POM" ]; then
    echo "self-built GeckoView AAR not found: $GV_AAR" >&2
    echo "run: sh scripts/build-gecko-android.sh $ABI_NAME" >&2
    exit 1
fi
mkdir -p "$ROOT/.build"
WORK="$(mktemp -d "$ROOT/.build/android.XXXXXX")"
trap 'rm -rf "$WORK"' EXIT
cd "$ROOT"
mkdir -p "$ENGINE/deps" "$WORK/lib/$ABI" "$WORK/classes" "$WORK/dex" "$WORK/aar" \
    "$WORK/assets" "$WORK/gen" "$(dirname "$OUT")"
python3 scripts/fetch_android_deps.py "$ENGINE/deps" "$GV_POM" > "$WORK/deps.txt"
"$TOOLS/ndk/toolchains/llvm/prebuilt/linux-x86_64/bin/$CLANG_TARGET-clang" -shared -O2 -std=c11 \
    -Icore/include -Iui/include -I"$JDK/include" -I"$JDK/include/linux" \
    core/src/baccus_core.c core/src/features_table.c core/src/baccus_ext.c \
    core/src/baccus_light.c \
    ui/src/baccus_ui.c platform/android/jni/baccus_jni.c \
    -o "$WORK/lib/$ABI/libbaccus.so"
: > "$WORK/jars.txt"
: > "$WORK/manifests.txt"
: > "$WORK/packages.txt"
INDEX=0
for ARTIFACT in "$GV_AAR" $(cat "$WORK/deps.txt"); do
    case "$ARTIFACT" in
        *.jar)
            echo "$ARTIFACT" >> "$WORK/jars.txt"
            ;;
        *.aar)
            INDEX=$((INDEX + 1))
            DIR="$WORK/aar/$INDEX"
            mkdir -p "$DIR"
            (cd "$DIR" && unzip -q -o "$ARTIFACT")
            if [ -f "$DIR/classes.jar" ]; then
                echo "$DIR/classes.jar" >> "$WORK/jars.txt"
            fi
            for JAR in "$DIR"/libs/*.jar; do
                if [ -f "$JAR" ]; then echo "$JAR" >> "$WORK/jars.txt"; fi
            done
            if [ -f "$DIR/AndroidManifest.xml" ]; then
                echo "$DIR/AndroidManifest.xml" >> "$WORK/manifests.txt"
                PACKAGE="$(sed -n 's/.*package="\([^"]*\)".*/\1/p' "$DIR/AndroidManifest.xml" | head -1)"
                if [ -n "$PACKAGE" ]; then echo "$PACKAGE" >> "$WORK/packages.txt"; fi
            fi
            if [ -d "$DIR/assets" ]; then
                cp -R "$DIR/assets/." "$WORK/assets/"
            fi
            if [ -d "$DIR/jni/$ABI" ]; then
                cp "$DIR/jni/$ABI/"*.so "$WORK/lib/$ABI/" 2>/dev/null || true
            fi
            ;;
    esac
done
cp extensions/framework/convert.js platform/android/assets/convert.js
cp extensions/framework/baccus-shim.js platform/android/assets/baccus-shim.js
cp -R platform/android/assets/. "$WORK/assets/"
TOR_AAR="$ENGINE/tor/tor-android-0.4.9.18.1.aar"
if [ ! -f "$TOR_AAR" ]; then
    mkdir -p "$ENGINE/tor"
    curl -fL -o "$TOR_AAR" "https://repo1.maven.org/maven2/info/guardianproject/tor-android/0.4.9.18.1/tor-android-0.4.9.18.1.aar"
fi
unzip -q -o -j "$TOR_AAR" "jni/$ABI/libtor.so" -d "$WORK/lib/$ABI" || true
mkdir -p "$WORK/assets/tor"
unzip -q -o -j "$TOR_AAR" "res/raw/geoip" "res/raw/geoip6" -d "$WORK/assets/tor" || true
cp profile/user.js "$WORK/assets/profile-user.js"
python3 scripts/merge_android_manifest.py platform/android/AndroidManifest.xml \
    "$WORK/AndroidManifest.xml" $(cat "$WORK/manifests.txt")
RES_ZIPS=""
"$BT/aapt2" compile --dir platform/android/res -o "$WORK/res-app.zip"
RES_ZIPS="$WORK/res-app.zip"
INDEX=0
for DIR in "$WORK"/aar/*/; do
    INDEX=$((INDEX + 1))
    if [ -d "$DIR/res" ] && [ -n "$(find "$DIR/res" -type f | head -1)" ]; then
        "$BT/aapt2" compile --dir "$DIR/res" -o "$WORK/res-$INDEX.zip"
        RES_ZIPS="$RES_ZIPS $WORK/res-$INDEX.zip"
    fi
done
EXTRA_PACKAGES="$(sort -u "$WORK/packages.txt" | paste -sd: -)"
"$BT/aapt2" link -o "$WORK/unsigned.apk" -I "$ANDROID_JAR" \
    --manifest "$WORK/AndroidManifest.xml" \
    -A "$WORK/assets" $RES_ZIPS \
    --java "$WORK/gen" --extra-packages "$EXTRA_PACKAGES" \
    -0 ja \
    --min-sdk-version 26 --target-sdk-version 34 --version-code 1 --version-name 1.0
find platform/android/src "$WORK/gen" -name "*.java" > "$WORK/sources.txt"
CLASSPATH="$(paste -sd: "$WORK/jars.txt")"
"$JDK/bin/javac" -encoding UTF-8 -source 8 -target 8 \
    -cp "$ANDROID_JAR:$CLASSPATH" -d "$WORK/classes" @"$WORK/sources.txt"
(cd "$WORK/classes" && "$JDK/bin/jar" cf "$WORK/app.jar" .)
JAVA_HOME="$JDK" "$BT/d8" --release --min-api 26 --lib "$ANDROID_JAR" \
    --output "$WORK/dex" "$WORK/app.jar" $(cat "$WORK/jars.txt")
cd "$WORK"
(cd dex && zip -q ../unsigned.apk classes*.dex)
zip -q -0 unsigned.apk "lib/$ABI/"*.so
"$BT/zipalign" -f -p 4 unsigned.apk aligned.apk
if [ ! -f "$TOOLS/baccus-debug.keystore" ]; then
    "$JDK/bin/keytool" -genkeypair -keystore "$TOOLS/baccus-debug.keystore" \
        -alias baccus -keyalg RSA -keysize 2048 -validity 10000 \
        -storepass android -keypass android -dname "CN=Baccus,O=kyrokage-ame,C=JP"
fi
JAVA_HOME="$JDK" "$BT/apksigner" sign --ks "$TOOLS/baccus-debug.keystore" \
    --ks-pass pass:android --key-pass pass:android --out "$OUT" aligned.apk
JAVA_HOME="$JDK" "$BT/apksigner" verify --verbose "$OUT"
"$BT/aapt2" dump badging "$OUT" | head -5
unzip -l "$OUT" | grep -E "lib/$ABI/(libxul|libtor|libbaccus)\.so"
ls -lh "$OUT"
sha256sum "$OUT"
echo "$OUT"
