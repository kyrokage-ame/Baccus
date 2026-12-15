# Androidビルド

[トップ](../README.md)

## 対象

- アプリ名: Baccus
- パッケージ: app.kyrokageame.baccus
- バージョン: 1.0
- versionCode: 1
- アーキテクチャ: arm64-v8a
- minSdk: 26
- targetSdk: 34
- 言語: Java、C11
- Web表示: エンジンなし（シェルのみ）
- ネイティブライブラリ: `lib/arm64-v8a/libbaccus.so` 207,336 bytesのみ。`libxul.so`、`libtor.so`、`assets/omni.ja`は無い（エンジンなし、シェルのみ）
- パッチ25件とsm-nojit（`0022`〜`0026`）の適用状態は[gecko.md](gecko.md)の表に書く。Android arm64はエンジンなし（シェルのみ）で未適用である。軽量プロファイルはprefsで適用する
- アプリアイコン既定: ホワイト（`@mipmap/ic_launcher_white`、adaptive icon）。テーマとは別に選択でき、テーマ写真（写真選択、オーバーレイ・ぼかし・明るさ）もある
- 設定: フルスクリーン。セクション順はプライバシー、DNS設定、PDF、性能、基本、拡張機能、カスタム、見た目、ホームページ、スクリプト、エンジン、About。Aboutに「About Baccus」と「GitHub」を並べて置く
- My初期項目はTorとWeb操作99件の合計100件で、iOS・デスクトップと同一。固定ボタン初期値はRSS（NHKニュース）
- ホームページ: ウィジェット初期空、設定で細かく編集。タブ一覧表示は「Home Page」、ファビコンは白背景のアプリアイコン、詳細は`home://page`、アドレス欄は空。サイト表示中はドメインのみ表示
- 検索エンジン: 18種＋カスタムURLの合計19選択肢
- Tor: 基本設定のON/OFF、既定OFF、状態表示（[tor.md](tor.md)）。Torのすぐ下に「JITオフ」（既定OFF、再起動後に反映）があり、ONで`javascript.options.disable_jit`等と自前ビルドGeckoViewの`setJavaScriptJitEnabled`経路でsm-nojitの新ノーJIT層へ切り替える。実エンジンでの確認は未検証である（エンジンなし）
- 拡張機能: 自動インストール→有効化確認→一覧表示、一覧タップで設定ページ。ストア導線の表示は「Firefox」のみ（[extensions.md](extensions.md)）

## 必要なもの

- JDK 17
- Android build-tools 34
- Android platform 34
- Android NDK
- Python 3
- GeckoView AARは含めない（エンジンなし、シェルのみ）
- tor-android 0.4.9.18.1 AAR（スクリプトが取得する）

公式配布のGeckoView AARは最終版に使わない。APKにはGeckoView AARを含めない（エンジンなし）。

## 手順

```sh
sh scripts/build_android.sh /path/to/Baccus-v1.0-arm64.apk
```

## スクリプトの処理

1. GeckoView AARは含めない（エンジンなし、シェルのみ）。
2. NDK clangで`core/`、`ui/`、JNIをarm64共有ライブラリにコンパイルする。
3. AAR内のclasses.jar、assets、`jni/arm64-v8a/*.so`（libxul.so等）を取り出す。
4. tor-androidから`libtor.so`とGeoIP（geoip/geoip6）を取り出す。
5. `aapt2 compile`/`aapt2 link`でリソース、assets（features.json、home、welcome等）を束ねる。
6. `javac`と`d8`で`classes.dex`を作成する。
7. `zipalign`で整列し、`apksigner`で署名する。
8. `apksigner verify`と`aapt2 dump badging`で検証する。

## 未検証

- 実機での起動と操作は未検証。
- 拡張機能ストアからの実インストール・有効化、AdGuardの実効性は未検証。
- Tor実接続は未検証。
- GeckoView AARは含めない（エンジンなし）。
