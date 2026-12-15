# sm-nojit

sm-nojit は Baccus作者の私が以前に作り、未公開だった独自開発物である。SpiderMonkey の Portable Baseline Interpreter を土台にしたノーJIT高速化層で、JIT が使えない環境（実行可能メモリ確保失敗、W^X、iOS、JIT 未対応 CPU）、`MOZ_JS_NOJIT_TIER=1`、`javascript.options.disable_jit=true` のときに新層へ自動で切り替わる。それ以外は通常の JIT。

## 原版と移植版

- `original/` : 原版そのまま。Firefox ESR 153.9.0（FIREFOX_153_9_0esr_RELEASE, ddb95fa1bb32）向け。パッチ4本、mozconfigs、bench、results、scripts、fetch.sh を含む。改変していない。
- 移植版 : Gecko 162.0（Mozilla 公式 firefox-162.0.source.tar.xz）向け。`patches/gecko/` 直下の 0022〜0026。Baccus の既存パッチ 0001〜0018、0020、0021 の後に当てる。
- `mozconfigs/`、`bench/`、`scripts/` : 原版から写したもの。162.0 でも同じ形式で使う。`bench/octane/` は `scripts/fetch-octane.sh` で取得する（同梱していない）。
- `results/` : 162.0 移植版の計測結果。原版の計測結果は `original/results/`。

## 対応表

| 原版（ESR 153.9） | 移植版（162.0） | 内容 |
|---|---|---|
| patches/0001-js-nojit-tier.patch | ../0022-baccus-js-nojit-tier.patch | 新層本体（js/src） |
| patches/0002-gecko-disable-jit-pref.patch | ../0023-baccus-gecko-disable-jit-pref.patch | `javascript.options.disable_jit` |
| patches/0003-geckoview-jit-setting.patch | ../0024-baccus-geckoview-jit-setting.patch | GeckoRuntimeSettings.setJavaScriptJitEnabled |
| patches/0004-fenix-jit-off-toggle.patch | ../0025-baccus-fenix-jit-off-toggle.patch | Fenix 設定画面「JavaScript の JIT をオフにする」 |
| （なし） | ../0026-baccus-mozconfig-nojit.patch | Baccus mozconfig へ `--enable-jit` と `--enable-portable-baseline-interp` を追加 |

## ビルド条件

新層は `--enable-portable-baseline-interp` と `--enable-jit` の両方が必要。前者だけだと JIT が既定で無効になり、通常 JIT との自動切替にならない。`mozconfigs/` の各ファイルと Baccus の `.mozconfig.baccus*`（0026）は両方を指定している。

## 設定経路

- pref: `javascript.options.disable_jit`（既定 false）。`js/xpconnect/src/nsXPConnect.cpp` の InitJSEngine が JS エンジン初期化前に読み、true なら JS::DisableJitBackend() を呼ぶ。DisableJitBackend は JS_Init 前にしか呼べず、そのプロセスでは取り消せない。したがって設定変更は、次に起動するプロセスから効く。全面反映にはアプリ再起動が必要。
- Android（ソースビルドした GeckoView）: `GeckoRuntimeSettings.Builder.javaScriptJitEnabled(false)` または `GeckoRuntimeSettings.setJavaScriptJitEnabled(false)`。内部では同じ pref を書く。公式配布の GeckoView AAR にはこのメソッドが無いため、公式 AAR を使うシェルからは呼べない。
- Fenix: 設定画面のトグル（0025）。Baccus シェルは Fenix を使わないため、Baccus 側の相当物は上記 pref と GeckoView 設定である。
- 環境変数: `MOZ_JS_NOJIT_TIER=1` でも新層になる（0022）。

## 計測とテスト

```
scripts/fetch-octane.sh
scripts/build.sh linux-x86_64 <gecko-162.0>
scripts/bench.sh <js>
scripts/test.sh <gecko-162.0> <objdir> <out>
```

移植の差分、対象ごとの適用状態、計測値は `build/sm-nojit-port.md` と `build/sm-nojit-bench.tsv`（リポジトリ直下の build/）に記録する。実測値、既知の失敗、移植・再利用の手順は `README/sm-nojit.md`（英語は `README-EN/sm-nojit.md`）に書く。

## ライセンス

sm-nojit（原版 `original/` と移植版 0022〜0026）は MPL-2.0。全文はこのフォルダの `LICENSE`（リポジトリ直下の `LICENSE` と同じ）。SpiderMonkey のファイルを改変するため、改変ファイルとパッチも MPL-2.0 である。Gecko 本体は同梱せず、公式ソースを取得してパッチを当てる方式でも、取得したソースと改変ファイルのライセンスは MPL-2.0 のまま変わらない。Octane ベンチは `scripts/fetch-octane.sh` で取得するもので同梱せず、BSD 3-Clause。ファイル単位の区別はリポジトリ直下の `NOTICE` に書く。
