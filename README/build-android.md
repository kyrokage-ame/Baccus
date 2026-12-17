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
- Web表示: Gecko 162.0自前ビルド実体を同梱
- ネイティブライブラリ: `lib/arm64-v8a/libxul.so`、`libtor.so`、`libbaccus.so`、`assets/omni.ja`を同梱する
- パッチ25件とsm-nojit（`0022`〜`0026`）の適用状態は[gecko.md](gecko.md)の表に書く。Android arm64はGecko 162.0自前ビルド実体を同梱で適用済みである。軽量プロファイルはprefsで適用する
- アプリアイコン既定: ホワイト（`@mipmap/ic_launcher_white`、adaptive icon）。テーマとは別に選択でき、テーマ写真（写真選択、オーバーレイ・ぼかし・明るさ）もある
- 設定: フルスクリーン。セクション順はプライバシー、DNS設定、PDF、性能、基本、拡張機能、カスタム、見た目、ホームページ、スクリプト、エンジン、About。Aboutに「About Baccus」と「GitHub」を並べて置く
- My初期項目はTorとWeb操作99件の合計100件で、iOS・デスクトップと同一。固定ボタン初期値はRSS（NHKニュース）
- ホームページ: ウィジェット初期空、設定で細かく編集。タブ一覧表示は「Home Page」、ファビコンは白背景のアプリアイコン、詳細は`home://page`、アドレス欄は空。サイト表示中はドメインのみ表示
- 検索エンジン: 19種＋カスタムURL
- Tor: 基本設定のON/OFF、既定OFF、状態表示（[tor.md](tor.md)）。Torのすぐ下に「JITオフ」（既定OFF、再起動後に反映）があり、ONで`javascript.options.disable_jit`等と自前ビルドGeckoViewの`setJavaScriptJitEnabled`経路でsm-nojitの新ノーJIT層へ切り替える。実エンジンでの確認である（Gecko 162.0自前ビルド実体を同梱）
- 拡張機能: 自動インストール→有効化確認→一覧表示、一覧タップで設定ページ。ストア導線の表示は「Firefox」のみ（[extensions.md](extensions.md)）

## 必要なもの

- JDK 17
- Android build-tools 34
- Android platform 34
- Android NDK
- Python 3
- 自前ビルドGeckoView 162.0を同梱する
- tor-android 0.4.9.18.1 AAR（スクリプトが取得する）

公式配布のGeckoView AARは使わず、自前ビルドGeckoView 162.0をAPKに同梱する。

## 手順

```sh
sh scripts/build_android.sh /path/to/Baccus-v1.0-android-arm64.apk
```

## スクリプトの処理

1. 自前ビルドGeckoView 162.0を同梱する。
2. NDK clangで`core/`、`ui/`、JNIをarm64共有ライブラリにコンパイルする。
3. AAR内のclasses.jar、assets、`jni/arm64-v8a/*.so`（libxul.so等）を取り出す。
4. tor-androidから`libtor.so`とGeoIP（geoip/geoip6）を取り出す。
5. `aapt2 compile`/`aapt2 link`でリソース、assets（features.json、home、welcome等）を束ねる。
6. `javac`と`d8`で`classes.dex`を作成する。
7. `zipalign`で整列し、`apksigner`で署名する。
8. `apksigner verify`と`aapt2 dump badging`で確認する。

