#!/bin/sh
set -eu
ABI_NAME="${1:-arm64}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
ENGINE_SRC="${BACCUS_ENGINE_SRC:-$HOME/workspace/iphone7-browser/engine-src}"
SRC="${BACCUS_GECKO_SRC:-$ENGINE_SRC/firefox-162.0}"
TOOLS="${BACCUS_TOOLS:-$HOME/workspace/tools}"
SDK="$TOOLS/android-sdk"
NDK="$TOOLS/ndk-r30"
JDK="$TOOLS/jdk25"
DL="$TOOLS/downloads-android"
case "$ABI_NAME" in
    arm64) RUST_TARGET="aarch64-linux-android"; CLANG_TARGET="aarch64-linux-android26" ;;
    arm) RUST_TARGET="thumbv7neon-linux-androideabi"; CLANG_TARGET="armv7a-linux-androideabi26" ;;
    x86) RUST_TARGET="i686-linux-android"; CLANG_TARGET="i686-linux-android26" ;;
    x86_64) RUST_TARGET="x86_64-linux-android"; CLANG_TARGET="x86_64-linux-android26" ;;
    *) echo "unsupported ABI: $ABI_NAME" >&2; exit 1 ;;
esac
mkdir -p "$DL"
if [ ! -x "$JDK/bin/java" ]; then
    if [ ! -f "$DL/jdk25.tar.gz" ]; then
        curl -fL -o "$DL/jdk25.tar.gz.part" "https://api.adoptium.net/v3/binary/version/jdk-25.0.5%2B8/linux/x64/jdk/hotspot/normal/eclipse"
        mv "$DL/jdk25.tar.gz.part" "$DL/jdk25.tar.gz"
    fi
    mkdir -p "$JDK"
    tar -xzf "$DL/jdk25.tar.gz" -C "$JDK" --strip-components=1
fi
if [ ! -f "$NDK/source.properties" ]; then
    if [ ! -f "$DL/ndk-r30.zip" ]; then
        curl -fL -o "$DL/ndk-r30.zip.part" "https://dl.google.com/android/repository/android-ndk-r30-linux.zip"
        mv "$DL/ndk-r30.zip.part" "$DL/ndk-r30.zip"
    fi
    unzip -q -o "$DL/ndk-r30.zip" -d "$DL/ndk-extract"
    rm -rf "$NDK"
    mv "$DL/ndk-extract/android-ndk-r30" "$NDK"
fi
if [ ! -x "$SDK/cmdline-tools/23.0/bin/sdkmanager" ]; then
    if [ ! -f "$DL/cmdline-tools.zip" ]; then
        curl -fL -o "$DL/cmdline-tools.zip.part" "https://dl.google.com/android/repository/commandlinetools-linux-16111833_latest.zip"
        mv "$DL/cmdline-tools.zip.part" "$DL/cmdline-tools.zip"
    fi
    mkdir -p "$SDK/cmdline-tools"
    unzip -q -o "$DL/cmdline-tools.zip" -d "$DL/cmdline-extract"
    rm -rf "$SDK/cmdline-tools/23.0"
    mv "$DL/cmdline-extract/cmdline-tools" "$SDK/cmdline-tools/23.0"
fi
if [ ! -d "$SDK/platforms/android-37.2" ]; then
    if [ ! -f "$DL/platform-37.2.zip" ]; then
        curl -fL -o "$DL/platform-37.2.zip.part" "https://dl.google.com/android/repository/platform-37.2_r02.zip"
        mv "$DL/platform-37.2.zip.part" "$DL/platform-37.2.zip"
    fi
    rm -rf "$DL/platform-extract"
    mkdir -p "$DL/platform-extract" "$SDK/platforms"
    unzip -q -o "$DL/platform-37.2.zip" -d "$DL/platform-extract"
    rm -rf "$SDK/platforms/android-37.2"
    mv "$DL/platform-extract/android-37.2" "$SDK/platforms/android-37.2"
fi
if [ ! -d "$SDK/platform-tools" ]; then
    if [ ! -f "$DL/platform-tools.zip" ]; then
        curl -fL -o "$DL/platform-tools.zip.part" "https://dl.google.com/android/repository/platform-tools-latest-linux.zip"
        mv "$DL/platform-tools.zip.part" "$DL/platform-tools.zip"
    fi
    unzip -q -o "$DL/platform-tools.zip" -d "$SDK"
fi
if [ ! -x "$SDK/emulator/emulator" ]; then
    if [ ! -f "$DL/emulator.zip" ]; then
        curl -fL -o "$DL/emulator.zip.part" "https://dl.google.com/android/repository/emulator-linux_x64-17110731.zip"
        mv "$DL/emulator.zip.part" "$DL/emulator.zip"
    fi
    unzip -q -o "$DL/emulator.zip" -d "$SDK"
fi
if [ ! -f "$TOOLS/bundletool.jar" ]; then
    curl -fL -o "$TOOLS/bundletool.jar.part" "https://github.com/google/bundletool/releases/download/1.18.3/bundletool-all-1.18.3.jar"
    mv "$TOOLS/bundletool.jar.part" "$TOOLS/bundletool.jar"
fi
export ANDROID_BUNDLETOOL_PATH="$TOOLS/bundletool.jar"
if [ ! -x "$TOOLS/gradle-9.9.1/bin/gradle" ]; then
    if [ ! -f "$DL/gradle-9.9.1-bin.zip" ]; then
        curl -fL -o "$DL/gradle-9.9.1-bin.zip.part" "https://services.gradle.org/distributions/gradle-9.9.1-bin.zip"
        mv "$DL/gradle-9.9.1-bin.zip.part" "$DL/gradle-9.9.1-bin.zip"
    fi
    unzip -q -o "$DL/gradle-9.9.1-bin.zip" -d "$TOOLS"
fi
export RUSTUP_HOME="${RUSTUP_HOME:-$ENGINE_SRC/rustup}"
export CARGO_HOME="${CARGO_HOME:-$ENGINE_SRC/cargo}"
export JAVA_HOME="$JDK"
export ANDROID_SDK_ROOT="$SDK"
export ANDROID_HOME="$SDK"
export ANDROID_NDK_HOME="$NDK"
export LIBCLANG_PATH="${LIBCLANG_PATH:-$ENGINE_SRC/host-tools/libclang}"
mkdir -p "$LIBCLANG_PATH"
ln -sf /usr/lib/x86_64-linux-gnu/libclang-23.so.23 "$LIBCLANG_PATH/libclang.so"
export WASI_SYSROOT="${WASI_SYSROOT:-$TOOLS/wasi/wasi-sdk-25.0-x86_64-linux/share/wasi-sysroot}"
export WASM_CC="${WASM_CC:-$TOOLS/wasi/wasi-sdk-25.0-x86_64-linux/bin/clang}"
export WASM_CXX="${WASM_CXX:-$TOOLS/wasi/wasi-sdk-25.0-x86_64-linux/bin/clang++}"
export HOST_CC=/usr/lib/llvm-23/bin/clang
export HOST_CXX=/usr/lib/llvm-23/bin/clang++
NDK_BIN="$NDK/toolchains/llvm/prebuilt/linux-x86_64/bin"
export CC="$NDK_BIN/clang"
export CXX="$NDK_BIN/clang++"
ln -sf clang "$NDK_BIN/clang,--target=$CLANG_TARGET"
ln -sf clang++ "$NDK_BIN/clang++,-std=gnu++20,--target=$CLANG_TARGET"
python3 - "$NDK_BIN" "$CLANG_TARGET" "$WASI_CC" "$WASI_CXX" "$WASI_SYSROOT" "$HOST_CXX" <<'PYEOF'
import pathlib
import sys
ndk = pathlib.Path(sys.argv[1])
target = sys.argv[2]
wasi_cc = pathlib.Path(sys.argv[3])
wasi_cxx = pathlib.Path(sys.argv[4])
sysroot = sys.argv[5]
host_cxx = pathlib.Path(sys.argv[6])
def wrapper(path, real, args):
    path = pathlib.Path(path)
    try:
        path.parent.mkdir(parents=True, exist_ok=True)
        if path.is_symlink() or path.exists():
            path.unlink()
        path.write_text("#!/bin/sh\nexec %s %s \"$@\"\n" % (real, args))
        path.chmod(0o755)
    except OSError:
        pass
def link(path, real):
    path = pathlib.Path(path)
    try:
        path.parent.mkdir(parents=True, exist_ok=True)
        if path.is_symlink() or path.exists():
            path.unlink()
        path.symlink_to(real)
    except OSError:
        pass
for suffix in (",-std=gnu++20,--target=" + target,
               ",-std=gnu++20,--target=%s,--target=%s" % (target, target),
               ",-std=gnu++20,-std=gnu++20,--target=" + target,
               ",-std=gnu++20,--target=%s,-std=gnu++20,--target=%s" % (target, target)):
    wrapper(ndk / ("clang++" + suffix), ndk / "clang++",
            "-std=gnu++20 --target=" + target)
link(ndk / ("clang,--target=%s,--target=%s" % (target, target)), "clang")
for suffix in (",-std=gnu++20", ",-std=gnu++20,-std=gnu++20"):
    wrapper(host_cxx.parent / (host_cxx.name + suffix), host_cxx, "-std=gnu++20")
link("%s,--sysroot=%s" % (wasi_cc, sysroot), wasi_cc)
link("%s,--sysroot=%s,--sysroot=%s" % (wasi_cc, sysroot, sysroot), wasi_cc)
for suffix in (",-std=gnu++20,--sysroot=" + sysroot,
               ",-std=gnu++20,--sysroot=%s,-std=gnu++20,--sysroot=%s" % (sysroot, sysroot),
               ",-std=gnu++20,--sysroot=%s,--sysroot=%s" % (sysroot, sysroot),
               ",--sysroot=" + sysroot):
    wrapper("%s%s" % (wasi_cxx, suffix), wasi_cxx,
            "-std=gnu++20 --sysroot=" + sysroot)
PYEOF
export AR="$NDK_BIN/llvm-ar"
export RANLIB="$NDK_BIN/llvm-ranlib"
export STRIP="$NDK_BIN/llvm-strip"
export NM="$NDK_BIN/llvm-nm"
export OBJDUMP="$NDK_BIN/llvm-objdump"
export CARGO_BUILD_JOBS="${CARGO_BUILD_JOBS:-1}"
export RUSTFLAGS="${RUSTFLAGS:--C debuginfo=0}"
export GRADLE_OPTS="${GRADLE_OPTS:--Xmx1g -Djava.net.preferIPv4Stack=true}"
export JAVA_TOOL_OPTIONS="${JAVA_TOOL_OPTIONS:-} -Djava.net.preferIPv4Stack=true"
export GRADLE_FLAGS="${GRADLE_FLAGS:-} -Djava.net.preferIPv4Stack=true"
export GRADLE_USER_HOME="${GRADLE_USER_HOME:-$ENGINE_SRC/gradle-home-android}"
mkdir -p "$GRADLE_USER_HOME"
python3 - "$GRADLE_USER_HOME/gradle.properties" <<'PYEOF'
import os
import sys
import urllib.parse
lines = [
    "org.gradle.workers.max=1",
    "org.gradle.daemon=false",
    "org.gradle.daemon.client.timeout=1800000",
    "systemProp.org.gradle.internal.http.connectionTimeout=120000",
    "systemProp.org.gradle.internal.http.socketTimeout=1800000",
    "systemProp.http.nonProxyHosts=localhost|127.0.0.1",
    "systemProp.https.nonProxyHosts=localhost|127.0.0.1",
    "systemProp.java.net.preferIPv4Stack=true",
    "org.gradle.parallel=false",
    "kotlin.daemon.jvmargs=-Xmx1g",
]
with open(sys.argv[1], "w") as f:
    f.write("\n".join(lines) + "\n")
PYEOF
export PATH="$ENGINE_SRC/host-tools/bin:$CARGO_HOME/bin:$JDK/bin:/usr/lib/llvm-23/bin:$PATH"
export MOZBUILD_STATE_PATH="${MOZBUILD_STATE_PATH:-$ENGINE_SRC/mozbuild-android}"
mkdir -p "$MOZBUILD_STATE_PATH"
if ! curl -s -m 5 --noproxy '*' -o /dev/null http://127.0.0.1:18080/plugins.gradle.org/m2/; then
    nohup python3 "$ROOT/scripts/maven-mirror.py" > "$ENGINE_SRC/maven-mirror.log" 2>&1 &
    sleep 3
fi
export MOZCONFIG="$ROOT/build/mozconfig.baccus-android-$ABI_NAME"
export MOZ_BUILD_DATE="${MOZ_BUILD_DATE:-20261215000000}"
for patch in "$ROOT"/patches/gecko/*.patch; do
    if git -C "$SRC" apply --reverse --check "$patch" 2>/dev/null; then
        echo "already-applied $(basename "$patch")"
    elif git -C "$SRC" apply --check "$patch" 2>/dev/null; then
        git -C "$SRC" apply "$patch"
        echo "applied $(basename "$patch")"
    else
        echo "not-applied-conflict $(basename "$patch")"
    fi
done
for patch in "$ROOT"/patches/gecko/0022-*.patch "$ROOT"/patches/gecko/0023-*.patch "$ROOT"/patches/gecko/0024-*.patch "$ROOT"/patches/gecko/0026-*.patch; do
    git -C "$SRC" apply --reverse --check "$patch"
done
python3 - "$SRC/Cargo.toml" <<'PYEOF'
import pathlib
import re
import sys
path = pathlib.Path(sys.argv[1])
text = path.read_text()
text = re.sub(r"(\[profile\.release\]\nopt-level = )2\n", r"\g<1>1\n", text, count=1)
for package in ("firefox-on-glean", "style", "gkrust"):
    header = f"[profile.release.package.{package}]"
    if header not in text:
        text = text.replace("\n# Megazord profiles:", f"\n{header}\nopt-level = 0\ncodegen-units = 16\n\n# Megazord profiles:", 1)
path.write_text(text)
PYEOF
rustup target add "$RUST_TARGET"
cd "$SRC"
cp gradle.properties "$ENGINE_SRC/gradle.properties.baccus-backup"
restore_gradle_properties() {
    cp "$ENGINE_SRC/gradle.properties.baccus-backup" "$SRC/gradle.properties"
}
trap restore_gradle_properties EXIT
sed -i 's/^org.gradle.jvmargs=.*/org.gradle.jvmargs=-Xmx1g -Xms256m -XX:MaxMetaspaceSize=512m -XX:+UseParallelGC -XX:ReservedCodeCacheSize=256m -Djava.net.preferIPv4Stack=true/' gradle.properties
sed -i 's/^org.gradle.parallel=true/org.gradle.parallel=false/' gradle.properties
attempt=1
if [ "${BACCUS_PHASE:-all}" != "buildonly" ]; then
until ./mach configure; do
    if [ "$attempt" -ge 10 ]; then
        exit 1
    fi
    attempt=$((attempt + 1))
    echo "mach configure retry $attempt"
    sleep 20
done
fi
if [ "${BACCUS_PHASE:-all}" = "configure" ]; then
    echo "configured $ABI_NAME"
    exit 0
fi
attempt=1
until ./mach build -j1; do
    if [ "$attempt" -ge 20 ]; then
        exit 1
    fi
    attempt=$((attempt + 1))
    echo "mach build retry $attempt"
    sleep 20
done
OBJDIR="$ENGINE_SRC/obj-baccus-android-$ABI_NAME"
find "$OBJDIR" -name "*.aar" -size +1M 2>/dev/null | head -20
ls -la "$OBJDIR/dist/bin" 2>/dev/null | head -30
case "$ABI_NAME" in
    arm64) ABI="arm64-v8a" ;;
    arm) ABI="armeabi-v7a" ;;
    x86) ABI="x86" ;;
    x86_64) ABI="x86_64" ;;
esac
if [ -z "$(find "$OBJDIR/gradle/maven" -name "*.aar" -size +1M 2>/dev/null | head -1)" ]; then
attempt=1
until ./mach gradle geckoview:publishDebugPublicationToMavenRepository; do
    if [ "$attempt" -ge 10 ]; then
        exit 1
    fi
    attempt=$((attempt + 1))
    echo "gradle publish retry $attempt"
    sleep 20
done
fi
AAR_SRC="$(find "$OBJDIR/gradle/maven" -name "*.aar" -size +1M | head -1)"
POM_SRC="$(find "$OBJDIR/gradle/maven" -name "*.pom" | head -1)"
if [ -z "$AAR_SRC" ] || [ -z "$POM_SRC" ]; then
    echo "published GeckoView AAR/POM not found under $OBJDIR/gradle/maven" >&2
    exit 1
fi
SELFBUILT="$ROOT/../engine/android-selfbuilt"
mkdir -p "$SELFBUILT"
cp "$AAR_SRC" "$SELFBUILT/geckoview-$ABI-162.0-baccus.aar"
cp "$POM_SRC" "$SELFBUILT/geckoview-$ABI-162.0-baccus.pom"
ls -la "$SELFBUILT/geckoview-$ABI-162.0-baccus.aar" "$SELFBUILT/geckoview-$ABI-162.0-baccus.pom"
sha256sum "$SELFBUILT/geckoview-$ABI-162.0-baccus.aar"
