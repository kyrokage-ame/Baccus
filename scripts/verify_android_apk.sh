#!/bin/sh
set -eu
APK="${1:?apk path}"
ABI="${2:-arm64-v8a}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TOOLS="${BACCUS_TOOLS:-$HOME/workspace/tools}"
SDK="$TOOLS/android-sdk"
BT="$(ls -d "$SDK"/build-tools/*/ | sort -V | tail -1)"
BT="${BT%/}"
ls -l "$APK"
sha256sum "$APK"
JAVA_HOME="$TOOLS/jdk" "$BT/apksigner" verify --verbose --print-certs "$APK"
"$BT/aapt2" dump badging "$APK" | head -8
"$BT/aapt2" dump badging "$APK" | grep -E "native-code|launchable-activity"
unzip -l "$APK" | grep -E "lib/$ABI/(libxul|libtor|libbaccus|libmozglue|libnss3)\.so|assets/(omni\.ja|features\.json)|classes[0-9]*\.dex"
python3 - "$APK" <<'PYEOF'
import json
import sys
import zipfile
z = zipfile.ZipFile(sys.argv[1])
features = json.loads(z.read("assets/features.json"))
print("features", len(features), features[0]["id"], features[-1]["id"])
names = z.namelist()
for name in names:
    if name.startswith("lib/"):
        print(name, z.getinfo(name).file_size)
PYEOF
for needle in "JITオフ" "javascript.options.disable_jit" "javaScriptJitEnabled" "My" "固定"; do
    if unzip -p "$APK" classes.dex classes2.dex classes3.dex 2>/dev/null | strings | grep -q "$needle"; then
        echo "dex-string-ok $needle"
    else
        echo "dex-string-missing $needle"
    fi
done
echo "verify-done $APK"
