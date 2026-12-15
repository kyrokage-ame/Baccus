# Gecko

[トップ](../README.md)

## ベース

- Firefox / Gecko 162.0（Mozilla公式ソース）
- 既定ref: `FIREFOX_162_0_RELEASE`
- 取得先: https://github.com/mozilla-firefox/firefox.git
- Gecko本体はこのリポジトリに含めない
- ライセンス: Gecko/FirefoxはMPL-2.0。対応ソースはMozilla公式Firefox 162.0ソースと本リポジトリの`patches/gecko/`。Firefox名・ロゴの商標は付与されない

## 方針

全対象のエンジンは、Mozilla公式162.0ソースにBaccusパッチ25件（sm-nojit含む）を適用した自前ビルド実体のみを使う。既製エンジン（公式GeckoView AAR、公式Firefoxビルド、他プロジェクト同梱ビルド）を入れた成果物は最終版に残さない。エンジンが入っていない対象は、その状態を明記する。軽量既定プロファイル（prefs）は自前ビルド実体にも適用する。

## 取得とパッチ

```sh
sh scripts/fetch-gecko.sh
sh scripts/fetch-gecko.sh FIREFOX_162_0_RELEASE gecko
sh scripts/apply-gecko-patches.sh gecko
sh scripts/verify-gecko-patches.sh gecko
```

パッチは25件（`patches/gecko/0001`〜`0018`、`0020`〜`0026`。`0019`は欠番）。内訳は[components.md](components.md)。

- `0001`〜`0015`: prefs、mozconfig、識別、SpiderMonkey、Tor、起動、WebExtension、テーマ、軽量化、jemalloc、ネットワーク、画像、SQLite、フォント
- `0016`〜`0018`、`0020`〜`0021`: iOS 15向け（デプロイメントターゲット、子プロセス、JIT、ツールチェーン、libc++）
- `0022`〜`0026`: sm-nojitの162.0移植版（下記）

対象ごとの状態は下の表に書く。SpiderMonkey js shellはパッチ25件適用後ソースからビルドした実体があり、それ以外の対象はエンジンなし（シェルのみ）である。

## sm-nojit

- sm-nojitはBaccus作者が以前に作り、未公開だった独自開発物である。第三者由来・既製部品ではない。SpiderMonkeyのPortable Baseline Interpreterを土台にしたノーJIT高速化層で、JITが使えない環境（実行可能メモリ確保失敗、W^X、iOS、JIT未対応CPU）、`MOZ_JS_NOJIT_TIER=1`、`javascript.options.disable_jit=true`のときに新層へ自動で切り替わる。それ以外は通常のJIT。
- 原版: `patches/gecko/sm-nojit/original/`。Firefox ESR 153.9.0向け、パッチ4本、mozconfigs、bench、results、scripts、fetch.shを含む。改変していない。原版を162.0へ適用したことにはしない。
- 移植版: Gecko 162.0向け。`patches/gecko/0022`（新層本体）、`0023`（`javascript.options.disable_jit`）、`0024`（GeckoViewの`setJavaScriptJitEnabled`）、`0025`（Fenix設定トグル。BaccusシェルはFenixを使わないため、Baccus側の相当物はprefとGeckoView設定）、`0026`（mozconfigへ`--enable-jit`と`--enable-portable-baseline-interp`を追加）。既存パッチ`0001`〜`0018`、`0020`、`0021`の後に当てる。
- `patches/gecko/sm-nojit/`直下の`mozconfigs/`、`bench/`、`scripts/`は原版から写したもので、162.0でも同じ形式で使う。`results/`は162.0移植版の計測結果、原版の計測結果は`original/results/`。対応表とビルド条件は`patches/gecko/sm-nojit/README.md`。
- ビルド条件: 新層は`--enable-portable-baseline-interp`と`--enable-jit`の両方が必要。前者だけだとJITが既定で無効になり、通常JITとの自動切替にならない。
- 設定経路: 設定「プライバシー」のTorのすぐ下に「JITオフ」がある（Tor→JITオフ→Tor状態、既定OFF）。ONで`javascript.options.disable_jit`等を切り替える。prefはJSエンジン初期化前に読まれ、そのプロセスでは取り消せないため、反映は次に起動するプロセスからで、全面反映にはアプリ再起動が必要。Androidは自前ビルドGeckoViewの`GeckoRuntimeSettings.setJavaScriptJitEnabled`経路も使う（公式配布AARにはこのメソッドが無い）。
- 対象ごとの適用状態と、JITオフ時の速度・メモリの実測値は下の表に書く。測っていない数値は書かない。

## 対象ごとのエンジン実体とパッチ状態

実物の確認方法（bytes、Version/BuildID、MANIFEST等）と合わせて書く。

| 対象 | エンジン実体 | 出所 | Baccusパッチ25件 | sm-nojit（0022〜0026） | 確認方法・数値 |
|---|---|---|---|---|---|
| iOS arm64（IPA） | なし（シェルのみ） | 自前シェル（エンジンなし） | 未適用 | 未適用 | IPA 4,336,066 bytes、entries 145、app binary 7,206,832 bytes、XULなし、`lib*.dylib` 0本、`application.ini`なし、features.json 444件、home/welcome同梱、Info.plist app.kyrokage-ame.baccus / 1.0 / MinimumOSVersion 15.0 |
| Android arm64（APK） | なし（シェルのみ） | 自前シェル（エンジンなし） | 未適用 | 未適用 | APK 1,018,108 bytes、entries 219、`libxul.so`なし、`omni.ja`なし、`libtor.so`なし、`libbaccus.so` 207,336 bytes、features.json 444件、home/welcome同梱、署名v2/v3検証OK、badging app.kyrokageame.baccus / versionCode 1 / versionName 1.0 |
| Android arm / x86 / x86_64 | Absent (C shell only) | Self-built (shell only) | Not applicable | Not applicable | Files under binaries/shell/ (bytes and sha256 in MANIFEST.txt) |
| Linux x86-64 / arm64 / x86 / arm / riscv64 / LoongArch | Absent (shell only) | Original shell + PC UI (profile and extension, no engine) | Not applied | Not applied | MANIFEST.txt in the Linux packages zip (engine contents by architecture: not included for every architecture), desktop-ui/profile/extensions/baccus@kyrokage-ame.xpi 388,216 bytes |
| Windows x86-64 / x86 / arm64 | Absent (shell only) | Original shell + PC UI (profile and extension, no engine) | Not applied | Not applied | .exe files under binaries/shell/ and desktop-ui/ (bytes and sha256 in MANIFEST.txt) |
| macOS arm64 / x86-64 | Absent (shell only) | Original shell + PC UI (profile and extension, no engine) | Not applied | Not applied | Files under binaries/shell/ and desktop-ui/ (bytes and sha256 in MANIFEST.txt) |
| SpiderMonkey js shell（Linux x86_64） | あり | Mozilla公式162.0ソース＋Baccusパッチ、ソースビルド | 25件適用 | 適用済み（0022〜0026） | 39,334,016 bytes（strip済み）、`print(1+1)`は2、JavaScript-C162.0、新層はcpp-interp比micro幾何平均1.63倍・Octane系幾何平均1.85倍、子プロセス最大RSS 18,968KB（単回計測） |
| iOS arm / arm64e | なし（Cシェルのみ） | 自前ビルド（シェルのみ） | 対象外 | 対象外 | 上記の表を参照 |

## 対象ごとの状態

- iOS arm / arm64e: Cシェルのみ。エンジンなし。
- その他の対象: 上の表のとおり。SpiderMonkey js shell以外はエンジンなし（シェルのみ）である。
- PC版UI（profile/user.js、profile/chrome/userChrome.css、profile/extensions/baccus@kyrokage-ame.xpi、autoconfig）はWindows、macOS、Linux各形式、Phoshに適用する。PocketMarketOSだけ例外で、同じprofile UIを含め、スマホ版UIそのまま（丸いタスクバーは検索欄を伸ばさずスマホ寸法、サイドバーそのまま）を使う。

## iOS arm64の構成

- 自前シェル（`platform/ios/Shell.m`＋`platform/ios/BCGeckoBackend.m`、Androidと同一UI、SceneDelegate起動）。エンジンなし（シェルのみ）。XUL直接で、公式Objective-C/C API（`MainProcessInit`/`ChildProcessInit`/`GeckoViewOpenWindow`）をdlopen+dlsymで呼ぶ。Helper appexとts_ptrace_jitは自前実装。
- Reynardのコード・パーツ・ツールバー・設定画面・バイナリは使用していない。参考は構成・組み込み方・考え方のみ。IPA内にReynard本体・OpenIn・GeckoViewバイナリ・libswift系は無い（entries 145を走査、該当0件）。リソース配置先の`Frameworks/GeckoView.framework/Frameworks/`はXUL内の固定文字列によるもので、GeckoViewバイナリ自体は含まない構成である。実物はエンジンなし（シェルのみ）で、XUL・`lib*.dylib`・`application.ini`は無い。
- Mozilla公式162.0ソースにiOS 15向けパッチ（`0016`〜`0018`、`0020`〜`0021`）と残りのBaccusパッチ・sm-nojitを適用して自前ビルドする。ビルド手順は[build-ios.md](build-ios.md)。実機（iPhone 7 / iOS 15.8.2）での起動・サイト表示・子プロセス起動・JIT報告は未検証。

## 軽量既定プロファイル

機能は削らず、既定値を軽い側に寄せる。カスタム設定と基本設定の性能オプションで戻せる。

- content process: iOSは2、Android・デスクトップは1（dom.ipc.processCount、webIsolated、extension）
- 事前生成プロセス: 無効（dom.ipc.processPrelaunch.enabled=false）
- Fission: 既定無効（fission.autostart=false）
- タブアンロード: 有効、非アクティブ5分（browser.tabs.min_inactive_duration_before_unload=300000）
- セッション復元: オンデマンド
- SpiderMonkey: Baseline/Ion/Warp/Wasm有効、Ionしきい値10000、GC割当しきい値16MB、GC高頻度上限256MB、メモリ上限512MB。JITオフ時はsm-nojitの新層（上記）
- 画像デコード保持上限: 65536KB、デコード単位32768バイト
- メモリキャッシュ: 16384KB（iOSは32768KB）、ディスクキャッシュ: 262144KB、メディアメモリキャッシュ: 16384KB
- bfcache: 1ページ、履歴エントリ25
- 自動再生: 既定ブロック（media.autoplay.default=1）
- プリフェッチ/予測: 無効、DNSプリフェッチ無効
- 接続数: 最大256、サーバーあたり4、DNSキャッシュ200件
- WebRender: GPU描画既定、ソフトウェアフォールバック設定あり、アニメーション最小
- テレメトリ等の送信系: 無効
- Tor: 既定OFF

## 軽量代替と自作実装

- `core/src/baccus_light.c`: アリーナアロケータ（固定バッファ、リセット一括解放）、上限付きLRUキャッシュ（最大64件）、画像デコード縮小計算（4000x3000を最大1024pxへ縮小しデコード量を48MBから4MB以下へ）、SQLite低メモリPRAGMA生成。make testで検証する。
- jemalloc: アリーナ2、dirty/muzzy decay 0、バックグラウンドスレッド無効をmozconfigに記載。アロケータ自体の置換は互換性検証ができないため見送り。
- ICUデータ削減、画像デコーダ置換、メディアコーデック削減、WebRenderシェーダ簡素化: 互換性検証ができないため見送り。理由は[components.md](components.md)の部品表。

## 実測

Linux x86_64、Firefox 162.0公式ビルド、headless、about:blank、単回測定（自前ビルド実体での再測定は未実施）。

- 軽量プロファイル: スクリーンショット完了992ms、アイドルRSS合計365,308KB
- 既定プロファイル: スクリーンショット完了1,582ms、アイドルRSS合計406,300KB
- 測定順序の影響を含む。iOS/Android実機は未検証。

SpiderMonkey単体の実測は[components.md](components.md)。パッチ25件適用後のjs shellは39,334,016 bytesで、新層はcpp-interp比micro幾何平均1.63倍・Octane系幾何平均1.85倍である。

## 未検証

- SpiderMonkey js shell以外の対象のエンジン実体（上の表のとおりエンジンなし）。
- 実機での起動・スクロール・ページ表示。iOSの子プロセス起動・JIT報告・拡張機能インストールの実効性。
- JITオフ切替の実効性と、JITオフ時の速度・メモリ（実測値のみ記入する）。
