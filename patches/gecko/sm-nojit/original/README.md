# sm-nojit

Firefox ESR 153.9.0 (FIREFOX_153_9_0esr_RELEASE, ddb95fa1bb32) + SpiderMonkey 新ノーJIT層

```
fetch.sh                  ESR を浅く取得しパッチ適用 (WITH_OCTANE=0 で Octane 取得なし)
patches/0001-js-nojit-tier.patch          新層本体 (js/src)
patches/0002-gecko-disable-jit-pref.patch javascript.options.disable_jit
patches/0003-geckoview-jit-setting.patch  GeckoRuntimeSettings.setJavaScriptJitEnabled
patches/0004-fenix-jit-off-toggle.patch   Fenix 設定画面「JavaScript の JIT をオフにする」
mozconfigs/               linux-x86_64 linux-aarch64 android-aarch64 android-x86_64 fenix-aarch64 browser-linux macos-aarch64 ios-aarch64 ios-sim-aarch64
scripts/build.sh <target> [gecko]
scripts/test.sh [gecko] [objdir] [out]    QEMU=qemu-aarch64-static QEMU_LD_PREFIX=/usr/aarch64-linux-gnu で aarch64
scripts/bench.sh <js>                     STOCK_PBL=<無改造PBLのjs> RUNS=5
results/                  計測値と既知の失敗一覧
```

```
./fetch.sh gecko
scripts/build.sh linux-x86_64 gecko
MOZ_JS_NOJIT_TIER=1 obj-linux-x86_64/dist/bin/js script.js
```

JIT が使えない環境 (実行可能メモリ確保失敗、W^X、iOS、JIT 未対応 CPU)、`MOZ_JS_NOJIT_TIER=1`、`javascript.options.disable_jit=true` のときに新層へ自動で切り替わる。それ以外は通常の JIT。
