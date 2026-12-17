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
PATH="$TOOLS/jdk/bin:$PATH" JAVA_HOME="$TOOLS/jdk" "$BT/apksigner" verify --verbose --print-certs "$APK"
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
python3 - "$APK" <<'PYEOF'
import sys
import zipfile
z = zipfile.ZipFile(sys.argv[1])
data = b"".join(z.read(n) for n in z.namelist() if n.startswith("classes") and n.endswith(".dex"))
for needle in ("JITオフ", "javascript.options.disable_jit", "javaScriptJitEnabled", "My", "固定"):
    print(("dex-string-ok " if needle.encode() in data else "dex-string-missing ") + needle)
PYEOF
echo "verify-done $APK"
