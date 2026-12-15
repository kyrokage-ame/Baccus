# 444機能

[トップ](../README.md)

## 数値

- 機能: 444（類似項目を統合した実数）
- ジャンル: 44
- パック: 44
- 単一ソース: `core/features.csv`
- 一覧: [FEATURES.md](../FEATURES.md)

## 生成

```sh
python3 scripts/generate_features.py
```

生成物: `core/src/features_table.c`、`platform/ios/Resources/features.json`、`platform/android/assets/features.json`、`extensions/packs/index.json`、`extensions/packs/pack-*.json`、`extensions/packs/pack-*.manifest.json`、`platform/ios/Resources/packs/`、`platform/android/assets/packs/`、`FEATURES.md`。

## 項目

各機能はid、key、genre、title、origin、type、default、options、min、max、effect、paramを持つ。typeは`b`（ON/OFF、163件）、`c`（選択、158件）、`s`（スライダー、58件）、`a`（アクション、65件）のいずれか。旧keyは`key_migration.json`で移行する。

## 設定画面

- フルスクリーン表示。セクション順はプライバシー、DNS設定、PDF、性能、基本、拡張機能、カスタム、見た目、ホームページ、スクリプト、エンジン、About。
- 基本項目とカスタム機能は分離する。Tor ON/OFF（既定OFF）とそのすぐ下のJITオフ（既定OFF、再起動後に反映）、タブ解放等の性能オプションはカスタムの外の基本設定に置く。エンジン節にカスタム機能数の項目は置かない。
- カスタム機能は設定の「カスタム機能」から開き、44ジャンルの折りたたみ式で444件を表示する。出典ブラウザ名・番号は表示しない。タイトル・キー・ジャンルで検索できる。
- Aboutセクションに「About Baccus」と「GitHub」を並べて置く。
- ホームページは初期空で、設定「ホームページ」でサイト・RSS・ニュースを細かく編集できる（追加・並び替え・削除、表示件数1〜30、サイズ）。タブ一覧表示は「Home Page」、詳細は`home://page`。
- My初期項目はTorとWeb操作99件の合計100件（全プラットフォーム共通）。固定ボタン初期値はRSS（NHKニュース）。
- テーマは24種とテーマ写真（写真選択、オーバーレイ・ぼかし・明るさ）。アプリアイコン既定はホワイトでテーマとは別に選択できる。
- 検索エンジンは18種＋カスタムURLの合計19選択肢。

## 結線

- レイアウトとテーマはUIへ反映する。
- CSS、JS、CSS変数はページ注入へ反映する。
- ブロックはコンテンツブロッカーと要素削除へ反映する。
- データ操作は保存、削除、書き出しへ反映する。
- アクション65件はiOSでは全件に専用処理がある。実機での実効性は未検証。Web閲覧中に使う操作はMy（初期100件）に集約し、サイドバー編集でも付けられる。iOSで実行経路が異なるMy項目は[ui.md](ui.md)に記録する。
- スライダーと選択は保存して再適用する。
