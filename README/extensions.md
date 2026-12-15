# 拡張機能

[トップ](../README.md)

## 追加の流れ（Android / iOS）

1. ストアページの「Baccusに追加」、またはファイル選択（`.xpi`、`.crx`、`.zip`、`.baccus-ext`、`manifest.json`を含むファイル群）から追加する。
2. ダウンロード完了後、自動でインストールする。ダウンロード欄に入るだけで終わらせない。
3. 有効化を確認し、拡張機能一覧に表示する。失敗した場合はエラーを表示する。
4. 一覧のタップで設定ページを開く。設定ページがなければポップアップ、なければ管理画面を開く。長押しで設定、ポップアップ、有効/無効、権限、削除を選べる。

- 設定画面のストア導線の表示は「Firefox」のみ（「拡張機能ストアを開く」、詳細「Firefox」）。
- 「Baccusに追加」は各ストアページとファイル追加に対応する。一部のストアページはデスクトップUAで開き、CRX等を変換して導入する。ファイル群からも追加できる。
- 拡張機能画面は白いBaccus UIで表示する。アイコンはパズルのピース。

## プラットフォーム差異

| 項目 | Android | iOS | デスクトップ |
|---|---|---|---|
| エンジン | 自前ビルドGeckoView 162.0のWebExtensionとして実行 | 自前ビルドGecko 162.0のWebExtensionとして実行（自動インストール→有効化確認→一覧、実機未検証） | 自前ビルドGecko 162.0のWebExtensionとして実行 |
| ポップアップ | 拡張ポップアップとして表示 | ページとして全画面表示 | Firefox標準のポップアップ表示 |
| 設定ページ | 拡張ページとして表示 | 拡張ページとして全画面表示 | Firefox標準の表示 |
| 背景スクリプト | Geckoで常駐 | Geckoで常駐する構成（実機未検証） | Geckoで常駐 |
| コンテンツスクリプト/CSS | Geckoで実行 | Geckoで実行 | Geckoで実行 |
| AdGuard系フィルタ | Geckoで実行する経路に修正済み（実機未検証） | Geckoで実行する経路（実機未検証） | Geckoで実行 |
| declarativeNetRequest | Geckoで実行 | Geckoで実行（`extensions.webextensions.dnr.enabled`等を有効化、実機未検証） | Geckoで実行 |
| 権限確認 | Geckoの確認表示 | 追加後に権限を表示 | Firefox標準の確認表示 |
| 未署名拡張 | 署名必須OFFで直接追加 | 署名必須OFF（`xpinstall.signatures.required=false`等）でストア・ファイルから直接追加 | Baccus拡張はautoconfigで起動のたびに再インストール。ファイル追加はabout:addons経由 |

## Baccus拡張

- マニフェスト: `manifest.json`
- 種類: theme、toolbar、sidebar、gesture、feature-pack、webextension、content-blocker
- パッケージ: zip、`.baccus-ext`
- ローダー: `core/src/baccus_ext.c`
- APIヘッダ: `core/include/baccus_ext.h`
- スキーマ: `extensions/framework/manifest.schema.json`
- シム: `extensions/framework/baccus-shim.js`
- ストア連携: `extensions/framework/store-content.js`
- デスクトップ用Baccus拡張: `profile/extensions/baccus@kyrokage-ame.xpi`（388,216 bytes）

## テーマ

`extensions/themes/`に24個ある: system、white、dark、black、blue、mono、proton-esr140、nova、photon、australis、ios12、future-neon、compact、touch、sepia、high-contrast、retro-gradient、sakura、forest、ocean、sunset、paper、glass、terminal。

各テーマは`manifest.json`と`theme.json`を持つ。トークンは色、角丸、余白、影、フォント倍率、ダーク指定。アプリ内のテーマ選択肢数はプラットフォームで異なる（iOS 24種、Android 5種）。加えて好きな写真を選ぶテーマ写真（オーバーレイ・ぼかし・明るさ調整）がある。アプリアイコン既定はホワイトで、テーマとは別に選択できる。

## example

- `extensions/examples/toolbar-button/`
- `extensions/examples/sidebar-panel/`
- `extensions/examples/gesture-pack/`
- `extensions/examples/theme-example/`
- `extensions/examples/adblock-test/`
- `extensions/examples/chrome-mv3-test/`

## 機能パック

- `extensions/packs/index.json`が44パックの目録。
- `extensions/packs/pack-*.json`がジャンル別機能データ。
- `extensions/packs/pack-*.manifest.json`がパックのマニフェスト。
- 起動時はパック目録と基本UIだけを使う。カスタム設定を開いたときにパックを読み込む。

## 拡張機能の形式

- Firefox: Manifest V2、`.xpi`、addons.mozilla.org
- Manifest V3: service worker、sidebar、`.crx`
- ファイル群: manifest.json、JS、CSS、HTML、アイコンを含むファイル群、zip、`.appex`バンドル内ファイル

API: tabs、storage、runtime messaging、webRequest、webRequestBlocking、declarativeNetRequest、contentScripts、scripting、userScripts、cookies、history、bookmarks、alarms、action/browserAction、sidebar、theme。名前空間は`browser.*`、`chrome.*`、`safari.*`、`opr.*`。

## ストア連携

対象URLは各ストアの拡張機能ページで、判定はストア連携コードに定義する。

ページ内のインストールボタンを検出して「Baccusに追加」に差し替える。見つからない場合は「Baccusに追加」ボタンを追加する。

## テスト

```sh
make test
node scripts/test_store.js
```

`make test`は拡張マニフェスト、テーマ、WebExtensionルール、cosmetic filtering、ストア判定、ダウンロードURL、パッケージ形式を検証する。`node scripts/test_store.js`はサンプルDOMでボタン差し替え、ボタン追加、クリック通知、シムの名前空間を検証する。

## 未検証

- 実機でのストア実ダウンロード、自動追加、有効化は未検証。
- AdGuardの実効性（Android/iOSとも）は未検証。
