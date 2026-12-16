# コア

[トップ](../README.md)

## ファイル

- `core/include/baccus_core.h`
- `core/include/baccus_ext.h`
- `core/src/baccus_core.c`
- `core/src/baccus_ext.c`
- `core/src/features_table.c`
- `core/features.csv`

`core/src/features_table.c` は `scripts/generate_features.py` が `core/features.csv` から生成する。

## 機能

- カスタム機能のレジストリ
- 44ジャンルの列挙
- 設定の初期値、取得、保存形式への変換、読み込み
- URL判定と検索URL生成
- ホスト名抽出
- タブ追加、削除、復元、複製、切替、凍結判定
- ジェスチャ判定
- アクセントカラーと輝度計算
- 履歴追加、重複統合、検索
- CSS、JS、CSS変数によるページ注入文字列生成
- 拡張マニフェスト解析
- 拡張レジストリ
- 権限判定
- テーマトークン解析
- Tor SOCKS5データ生成
- Tor bootstrap状態解析
- WebExtensionルール判定
- cosmetic filtering用CSS生成
- ストア判定、拡張ID抽出、ダウンロードURL生成
- 拡張パッケージ形式判定

## 依存

- C11標準ライブラリ
- libm

プラットフォーム固有APIは使わない。
