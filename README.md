<p align="center"><img src="logo.svg" alt="Baccus" width="160"></p>

# Baccus

built with meow by sqmrak, https://github.com/sqmrak/meow

[English](README-EN.md)

- バージョン: 1.0
- バンドルID: app.kyrokage-ame.baccus
- GitHub: https://github.com/kyrokage-ame/Baccus
- 対応プラットフォーム: Android、iOS、Windows、macOS、Linux

## エンジン

全対象のエンジンは、Mozilla公式Gecko 162.0ソースにBaccusパッチ25件（sm-nojit含む）を適用した自前ビルド実体を使う方針である。既製エンジン（公式GeckoView AAR、公式Firefoxビルド、他プロジェクト同梱ビルド）を入れた成果物は最終版に残さない。エンジンが入っていない対象は、その状態を明記する。対象ごとの適用状態と実物の数値は[README/gecko.md](README/gecko.md)の表に書く。SpiderMonkey js shell以外はエンジンなし（シェルのみ）である。

| 対象 | Web表示 |
|---|---|
| iOS arm64（IPA） | なし（シェルのみ） | 自前シェル（エンジンなし） | 未適用 | 未適用 | IPA 4,336,066 bytes、entries 145、app binary 7,206,832 bytes、XULなし、`lib*.dylib` 0本、`application.ini`なし、features.json 444件、home/welcome同梱、Info.plist app.kyrokage-ame.baccus / 1.0 / MinimumOSVersion 15.0 |
| Android arm64（APK） | なし（シェルのみ） | 自前シェル（エンジンなし） | 未適用 | 未適用 | APK 1,018,108 bytes、entries 219、`libxul.so`なし、`omni.ja`なし、`libtor.so`なし、`libbaccus.so` 207,336 bytes、features.json 444件、home/welcome同梱、署名v2/v3検証OK、badging app.kyrokageame.baccus / versionCode 1 / versionName 1.0 |
| デスクトップ | シェルのみ＋PC版UI（Baccus拡張・プロファイル）、エンジンなし |
| エンジンが入っていない対象 | 状態を[README/gecko.md](README/gecko.md)に記録する。Cシェルのみの場合はエンジンなしと明記する |

- iOS arm64 IPA: エンジンなし（シェルのみ）。IPA 4,336,066 bytes、XULなし、`lib*.dylib` 0本、`application.ini`なし。
- Reynardのコード・パーツ・ツールバー・設定画面・バイナリは使用していない。参考にしたのは構成・組み込み方・考え方のみで、流用はない。Helper appexとts_ptrace_jitは自前実装。IPA内にReynard本体・OpenIn・GeckoViewバイナリ・libswift系は無い（entries 145を走査、該当0件）。
- Gecko/FirefoxのライセンスはMPL-2.0。対応ソースはMozilla公式Firefox 162.0ソースと本リポジトリの`patches/gecko/`である。Firefox名・ロゴの商標は付与されない。
- パッチは25件（`patches/gecko/0001`〜`0018`、`0020`〜`0026`。`0019`は欠番）。内訳は[README/components.md](README/components.md)。
- sm-nojitはBaccus作者が以前に作り、未公開だった独自開発物である。原版はFirefox ESR 153.9向け（`patches/gecko/sm-nojit/original/`、改変なし）、移植版はGecko 162.0向け（`patches/gecko/0022`〜`0026`）で、区別して同梱する。詳細は[README/gecko.md](README/gecko.md)。
- 設定「プライバシー」のTorのすぐ下に「JITオフ」がある（Tor→JITオフ→Tor状態、既定OFF、再起動後に反映）。ONで`javascript.options.disable_jit`等を切り替え、sm-nojitの新ノーJIT層で実行する。対象ごとの適用状態は[README/gecko.md](README/gecko.md)の表のとおりで、SpiderMonkey js shell以外はエンジンなしのため実機・実エンジンでの切替確認は未検証である。

## 共通仕様

- サイドバー一番下の「My」（丸にMの文字アイコン）に、初期状態でTorとWeb操作99件の合計100件が入る（iOS・Android・デスクトップ共通）。編集は設定とMy最下部の「Myを編集」からで、機能・タブ一覧・サイドバー項目・サイト・RSSを追加・削除・並び替えできる。iOSで実行経路が異なる項目は[README/ui.md](README/ui.md)に記録する。
- ツールバーの固定ボタンは初期状態でRSS（NHKニュース）。設定で非表示／機能選択（My含む）／サイト固定／RSS固定ができ、名前・URLも編集できる。
- ホームページのウィジェットは初期状態で空。設定「ホームページ」でサイト・RSS・ニュースを追加・並び替え・削除でき、表示件数とサイズも設定できる。ホームページ上部は透過ロゴのみで、編集ボタンは置かない（PC版も同じ）。設定「ホームページ」先頭の「ホームページの壁紙」で写真を選ぶ・壁紙を使う・オーバーレイ（0〜80）・ぼかし（0〜24）・明るさ（-50〜50）・壁紙を削除を設定でき、全プラットフォーム同一の配置・文言で、テーマ写真と共通の写真・調整値を使う。
- タブ一覧ではホームを「Home Page」と表示し、ファビコンは白背景のアプリアイコン、詳細は`home://page`。ホーム表示中のアドレス欄は空で、アドレス欄に`home://page`と入力してもホームページに戻る。
- サイト表示中のアドレス欄は、タップするまでドメインのみ表示する。タップで全URL表示・全選択になる。
- テーマは24種に加え、好きな写真を選ぶテーマ写真（オーバーレイ・ぼかし・明るさ調整）がある。アプリアイコンの既定はホワイトで、テーマとは別に選択できる。
- PC版UIは白ベースで、枠・選択タブ・アドレスバー・ボタン・サイドバー・設定のアクセントはスマホ版ホワイト／システムと同じ青`#0060df`。テーマやスタイルを選んだ場合はそのアクセント色が優先される。PC版の上バーはスマホ版バーを横長にした自前バー（サイドバー・戻る・進む・再読み込み・アドレス欄・固定ボタン・新しいタブ、進捗はバー内）で、サイドバーはスマホ版と同じ左レール（項目＋最下部My）＋コンテンツ、タブ一覧は横長棒リストである。
- 検索エンジンは18種＋カスタムURLの合計19選択肢。カスタムはURLテンプレート（`%s`対応）。
- 設定のAboutセクションに「About Baccus」と「GitHub」を並べて置く。「About Baccus」はWelcome pageの再表示、「GitHub」は https://github.com/kyrokage-ame/Baccus をアプリ内で開く。
- 拡張機能はダウンロード・ファイル選択の後に自動でインストールし、有効化を確認して一覧に表示する。一覧のタップで設定ページを開く。設定画面のストア導線の表示は「Firefox」のみ。詳細とプラットフォーム差異は[README/extensions.md](README/extensions.md)。
- Torは既定OFF。状態表示と経路の差異は[README/tor.md](README/tor.md)。
- `ftp://`は自前クライアントで接続し、一覧とダウンロードまで行う（Android・iOS）。実サーバー接続は未検証。詳細は[README/pdf-schemes-dns.md](README/pdf-schemes-dns.md)。

## sm-nojit

sm-nojitはBaccus作者の私が以前に作り、未公開だった独自開発物である。SpiderMonkeyのPortable Baseline Interpreterを土台にしたノーJIT高速化層で、JITが使えない環境（実行可能メモリ確保失敗、W^X、iOS、JIT未対応CPU）、`MOZ_JS_NOJIT_TIER=1`、`javascript.options.disable_jit=true`のときに新層へ自動で切り替わる。それ以外は通常のJIT。JITには届かず、JITが使える環境では通常JITの方が速い。

原版はFirefox ESR 153.9向け（`patches/gecko/sm-nojit/original/`、改変なし）、移植版はGecko 162.0向け（`patches/gecko/0022`〜`0026`）で、区別して同梱する。

実測（Linux x86_64、SpiderMonkey単体、micro 8件とOctane系8件、5回中の最良値、計測中load average 1〜5のため比で読むこと）: 新層は通常インタプリタ比でmicro幾何平均1.63倍、Octane系幾何平均1.85倍。blinterp比ではmicro 0.79倍（新層が遅い）、Octane系1.19倍。baseline JIT比ではOctane系0.88倍、full JIT比では0.21倍。実機での速度は未検証。

既知の失敗: 原版はjit-tests 18件、jsapi-tests 453行。162.0移植版の再実行ではjsapi-tests失敗455件（全件segfault、JIT ABI系438件とその他17件で、その他17件は原版と一致、新しい種類は増えていない）、jit-testsはPASS 14551 / FAIL 24（原版の失敗は削除1件を除き全件再現、新規7件はメモリ不足kill 3件とJIT前提アサーション4件）。

移植・再利用の手順（パッチ適用、mozconfigs、bench/testスクリプト、他バージョンへの移植）は[README/sm-nojit.md](README/sm-nojit.md)に書く。

## ライセンス

- Baccus自前コード（`core/`、`ui/`、`platform/`、`extensions/`、`profile/`、`scripts/`等）とsm-nojitはMPL-2.0。全文は[LICENSE](LICENSE)。
- Gecko/SpiderMonkey/FirefoxはMPL-2.0で、本体はこのリポジトリに含めない。公式ソースを取得して`patches/gecko/`のパッチを当てる方式でも、取得したソースとパッチで改変したファイルのライセンスはMPL-2.0のまま変わらない。Geckoツリー内の他ライセンスのファイルは各自の表記を保つ。Firefox名・ロゴの商標は付与されない。
- TorはBSD 3-Clause（iOSのTor.frameworkはMIT、依存のOpenSSLはApache-2.0、libeventとzstdはBSD 3-Clause、liblzmaはパブリックドメイン）。meowはビルド道具で、クレジットは冒頭の1行。Octaneは取得して使うベンチで同梱せず、BSD 3-Clause。アイコン・ロゴはBaccus作者の制作物でMPL-2.0。ファイル単位の区別は[NOTICE](NOTICE)に書く。
- バイナリの対応ソースの入手方法: Geckoを含むバイナリは、Mozilla公式Firefox 162.0ソース（https://github.com/mozilla-firefox/firefox 、ref `FIREFOX_162_0_RELEASE`、またはfirefox-162.0.source.tar.xz）に本リポジトリの`patches/gecko/`を順に適用し（`scripts/apply-gecko-patches.sh`）、Baccus自前コードと組み合わせてビルドしたものである。Baccusのソースとパッチ一式は https://github.com/kyrokage-ame/Baccus と`Baccus-v1.0-source.tar.xz`で入手できる。対象ごとのエンジン状態と版は[README/gecko.md](README/gecko.md)と同梱MANIFESTに記録する。

## 詳細

- [iOSビルド](README/build-ios.md)
- [Androidビルド](README/build-android.md)
- [デスクトップと全バイナリ](README/build-desktop.md)
- [コア](README/core.md)
- [UI](README/ui.md)
- [拡張機能](README/extensions.md)
- [Gecko](README/gecko.md)
- [sm-nojit](README/sm-nojit.md)
- [ライセンス](NOTICE)（[LICENSE](LICENSE)）
- [Tor](README/tor.md)
- [444機能](README/features.md)
- [成果物と検証](README/release.md)
- [PDF・特殊スキーム・DNS](README/pdf-schemes-dns.md)
- [内部部品と高速化](README/components.md)
- [機能一覧](FEATURES.md)

## 構成

- `core/` C11。機能レジストリ、設定、タブ、履歴、URL判定、ジェスチャ判定、ページ注入、拡張レジストリ、WebExtensionホスト、ストア判定、Tor制御データ。
- `ui/` C11。レイアウト計算、描画コマンド生成、設定フィルタ。
- `extensions/` 拡張フレームワーク、テーマ、example、機能パック。
- `platform/ios/` Objective-C。自前シェル（エンジンなし）。
- `platform/android/` Java、GeckoView 162.0、JNI。
- `platform/desktop/` Cシェル。
- `profile/` デスクトップ用プロファイルとBaccus拡張XPI。
- `patches/gecko/` Gecko 162.0向けパッチ25件とsm-nojit（原版・移植版の区別は`patches/gecko/sm-nojit/README.md`）。
- `scripts/` 生成、取得、ビルド、検証スクリプト。
- `meow.toml` iOSビルド定義。

## 基本ビルド

```sh
python3 scripts/generate_features.py
make test
node scripts/test_store.js
sh scripts/verify-gecko-patches.sh <gecko-162.0-source-dir>
```

## 成果物

- `Baccus-v1.0-arm64.ipa` arm64
- `Baccus-v1.0-arm64.apk` arm64
- `Baccus-v1.0-source.tar.xz`
- `Baccus-v1.0-binaries.tar.xz`

サイズとsha256、未検証項目は[README/release.md](README/release.md)に書く。
