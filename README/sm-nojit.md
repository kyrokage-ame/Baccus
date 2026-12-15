# sm-nojit

[トップ](../README.md) / [Gecko](gecko.md)

sm-nojitは、Baccus作者が以前に作り、未公開だった独自開発物である。第三者由来・既製部品ではない。SpiderMonkeyのPortable Baseline Interpreter（PBL）を土台にしたノーJIT高速化層で、JITが使えない環境でも通常インタプリタより速くJavaScriptを実行するためのものである。ライセンスはMPL-2.0（[LICENSE](../LICENSE)、[NOTICE](../NOTICE)）。

## 仕組み

- 新層へ自動で切り替わる条件: JITが使えない環境（実行可能メモリ確保失敗、W^X、iOS、JIT未対応CPU）、環境変数`MOZ_JS_NOJIT_TIER=1`、`javascript.options.disable_jit=true`。それ以外は通常のJITで動く。
- ビルド条件: `--enable-portable-baseline-interp`と`--enable-jit`の両方が必要。前者だけだとJITが既定で無効になり、通常JITとの自動切替にならない。
- 設定経路: Baccusの設定「プライバシー」のTorのすぐ下の「JITオフ」（既定OFF）。ONで`javascript.options.disable_jit`等を切り替える。prefはJSエンジン初期化前に読まれ、そのプロセスでは取り消せないため、反映は次に起動するプロセスからで、全面反映にはアプリ再起動が必要。Androidは自前ビルドGeckoViewの`GeckoRuntimeSettings.setJavaScriptJitEnabled`経路も使う（公式配布AARにはこのメソッドが無い）。
- JITには届かない。JITが使える環境では通常JITの方が速い。新層は、JITが使えない場合の落ち先を通常インタプリタから引き上げるためのものである。

## 原版と移植版

| | 原版 | 移植版 |
|---|---|---|
| 対象 | Firefox ESR 153.9.0（FIREFOX_153_9_0esr_RELEASE, ddb95fa1bb32） | Gecko 162.0（Mozilla公式firefox-162.0.source.tar.xz） |
| 場所 | `patches/gecko/sm-nojit/original/`（改変なし） | `patches/gecko/0022`〜`0026` |
| パッチ | 0001〜0004の4本 | 0022〜0025が原版0001〜0004に対応、0026はBaccus mozconfig向けで原版に無い |
| 計測結果 | `original/results/` | `patches/gecko/sm-nojit/results/` |

原版を162.0へ適用したことにはしない。移植で手直しした箇所は`patches/gecko/sm-nojit/PORT-162.md`に記録する。`patches/gecko/sm-nojit/`直下の`mozconfigs/`、`bench/`、`scripts/`は原版から写したもので、162.0でも同じ形式で使う。対応表は`patches/gecko/sm-nojit/README.md`。

## 実測値（162.0移植版）

条件: Linux x86_64、SpiderMonkey単体（js shell、Baccusパッチ25件適用後ソースからビルド）、microベンチ8件とOctane系8件、5回中の最良値。計測中マシンのload averageが1〜5程度で絶対値は遅めに出ているため、同条件内の比で読むこと。生データは`patches/gecko/sm-nojit/results/bench-linux-x86_64-162.tsv`。実機（iPhone 7、Android）での速度は未検証。

幾何平均の比（新層 ÷ 比較対象。1より大きいほど新層が速い）:

| 比較対象 | micro 8件 | Octane系 8件 |
|---|---:|---:|
| 通常インタプリタ（cpp-interp） | 1.63倍 | 1.85倍 |
| blinterp | 0.79倍（新層が遅い） | 1.19倍 |
| baseline JIT | 新層は1.56倍の時間 | 0.88倍 |
| full JIT | 新層は約5.9倍の時間 | 0.21倍 |

個別の例: Octane richardsは新層537 / 通常インタプリタ228 / blinterp 745 / baseline JIT 1361。micro fib（ms、小さいほど速い）は新層216.5 / 通常インタプリタ478.6 / blinterp 123.7 / baseline JIT 47.8。micro sortだけは通常インタプリタより遅い（0.87倍）。alloc、fib、closureはblinterpの方が速い。

原版（ESR 153.9）の計測では通常インタプリタ比でmicro幾何平均1.58倍、Octane幾何平均1.80倍だった（`original/results/bench-linux-x86_64.tsv`）。162.0移植版も同程度である。

## 既知の失敗

- 原版（ESR 153.9）: jit-tests失敗18件（`original/results/jit-tests-failures.txt`）、jsapi-tests失敗453行（`original/results/jsapi-tests-failures.txt`）。
- 162.0移植版で再実行した結果:
  - jsapi-tests（`MOZ_JS_NOJIT_TIER=1`、全992件を1件ずつ実行）: 失敗455件、全件segfault。内訳はJIT ABI系438件とその他17件。その他17件は原版と名前まで一致。JIT ABI系の差は上流のテスト一覧変更によるもので、新しい失敗の種類は増えていない。一覧は`patches/gecko/sm-nojit/results/jsapi-tests-failures-162.txt`。JIT有効時は抽出確認した範囲で同テストが合格する。
  - jit-tests（`MOZ_JS_NOJIT_TIER=1`、`--jitflags=none --args=--portable-baseline-eager`、全件）: PASS 14551、FAIL 24、TIMEOUT 0、SKIP 291。原版の失敗18件のうち1件は162.0でファイル自体が削除され、残り17件は全件再現した。新規7件のうち3件はメモリ不足でkill（終了コード-9）、4件はJITヒント／プロファイラのJITフレーム前提のアサーション失敗で、既知の失敗と同じ種類。一覧は`patches/gecko/sm-nojit/results/jit-tests-failures-162.txt`。
- stock-pbl（無改造PBL）との比較計測は未実施。ブラウザ本体での動作と実機での起動・速度は、対象ごとの状態を[gecko.md](gecko.md)の表に書く。

## 移植・再利用の手順

### 162.0へ当てる（Baccusの通常手順）

```sh
sh scripts/fetch-gecko.sh 162.0 gecko
sh scripts/apply-gecko-patches.sh gecko
sh scripts/verify-gecko-patches.sh gecko
```

sm-nojitだけを使いたい場合は、`patches/gecko/0022`〜`0025`を素の162.0ツリーへ順に当て、mozconfigに`--enable-jit`と`--enable-portable-baseline-interp`の両方を入れる（0026はBaccusの`.mozconfig.baccus*`向けなので、自分のmozconfigに同じ2行を書けば不要）。0022はBaccusの既存パッチの後に当てる前提で文脈が合っている箇所があるため、単独で当てる場合はrejectが出たら下記の要領で手直しする。

### SpiderMonkey単体をビルドして測る

```sh
cd patches/gecko/sm-nojit
sh scripts/fetch-octane.sh
sh scripts/build.sh linux-x86_64 <gecko-162.0のパス>
MOZ_JS_NOJIT_TIER=1 obj-linux-x86_64/dist/bin/js script.js
sh scripts/bench.sh <jsのパス>
sh scripts/test.sh <gecko-162.0のパス> <objdir> <出力先>
```

- `scripts/build.sh <target> [gecko]`: `mozconfigs/<target>`を使ってビルドする。targetはlinux-x86_64、linux-aarch64、linux-x86、linux-arm、linux-riscv64、linux-loongarch64、android-aarch64、android-arm、android-x86、android-x86_64、fenix-aarch64、browser-linux、macos-aarch64、macos-x86_64、windows-x86_64、windows-x86、windows-aarch64、ios-aarch64、ios-sim-aarch64。`mozconfigs/app/`はアプリケーション用mozconfig15件（未検証の雛形。対象ごとのSDK・ツールチェーン指定は含まない）。実際にビルド確認できたのはLinux x86_64のSpiderMonkey単体のみで、他は未検証。
- `scripts/bench.sh <js>`: micro 8件とOctane系8件を測る。`RUNS`で回数（既定5、最良値を採用）、`STOCK_PBL=<無改造PBLのjs>`で比較対象を追加できる。Octane本体は`scripts/fetch-octane.sh`で取得する（同梱していない。ライセンスは[NOTICE](../NOTICE)）。
- `scripts/test.sh [gecko] [objdir] [out]`: `MOZ_JS_NOJIT_TIER=1`でjit-tests、jstests、jsapi-testsを実行し、失敗一覧を出力先へ書く。aarch64は`QEMU=qemu-aarch64-static QEMU_LD_PREFIX=/usr/aarch64-linux-gnu`で実行できる。
- 原版（ESR 153.9）を使う場合は`original/fetch.sh`でESRを取得してパッチを当て、同じスクリプト形式でビルド・計測できる（`original/README.md`）。

### 他のバージョンへ移植する

1. 対象バージョンの公式ソースを取得し、まず0022（新層本体、js/src配下13ファイル）を当てる。文脈ずれだけのrejectは前後のコードに合わせて直す。
2. 意味が変わる箇所は手直しが要る。162.0移植で実際に手直ししたのは次の種類で、他バージョンでも同じ場所を確認する: BaselineCacheIRCompilerのICハンドラ選択、EnterJitのgenerator resumeとPBLスタックチェック、JitContextの実行可能メモリprobeとフォールバック、PortableBaselineInterpretのAfterYield、nsXPConnectのdisable_jit読み取り、StaticPrefList.yamlの挿入位置、GeckoViewのapi.txt並びとapi-versionのsha1再計算、Fenix側の書式。詳細は`patches/gecko/sm-nojit/PORT-162.md`。
3. 0023（pref）、0024（GeckoView設定）、0025（Fenixトグル）を当てる。Fenixを使わない場合は0025は不要で、prefとGeckoView設定が相当物になる。
4. mozconfigに`--enable-jit`と`--enable-portable-baseline-interp`の両方を入れる。
5. SpiderMonkey単体をビルドし、JIT有効時、`MOZ_JS_NOJIT_TIER=1`時、`--no-jit-backend --portable-baseline-eager`時で同じスクリプトの出力が一致するか確認する。
6. `scripts/bench.sh`で計測し、`scripts/test.sh`で失敗一覧を取り、既知の失敗一覧（上記）と比べて新しい種類の失敗が増えていないか確認する。jsapi-testsは1プロセスで全件実行すると最初のJIT ABIテストでsegfaultして止まるため、1件ずつ実行する。
7. 移植したパッチと計測結果、失敗一覧を、対象バージョンが分かる形で残す。原版と移植版を混ぜない。

## ライセンス

sm-nojitはMPL-2.0。SpiderMonkeyのファイルを改変するため、改変ファイルとパッチもMPL-2.0である。Gecko本体はこのリポジトリに含めず、公式ソースを取得してパッチを当てる方式でも、取得したソースと改変ファイルのライセンスはMPL-2.0のまま変わらない。ファイル単位の区別と、バイナリ配布時のソース入手方法は[NOTICE](../NOTICE)に書く。
