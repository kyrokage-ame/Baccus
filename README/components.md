# 内部部品と高速化

[トップ](../README.md)

## 対象ごとの状態

全対象のエンジンはMozilla公式162.0ソース＋Baccusパッチ25件（sm-nojit含む）の自前ビルド実体を使う方針で、既製エンジンは最終版に残さない。対象ごとの適用状態と実物の数値は[gecko.md](gecko.md)の表に書く。SpiderMonkey js shell以外はエンジンなし（シェルのみ）である。

- SpiderMonkey（js shell、Linux x86_64）: ソースビルド実績あり（下記実測はパッチ15件時点）。パッチ25件適用後のjs shellは39,334,016 bytesで、新層はcpp-interp比micro幾何平均1.63倍・Octane系幾何平均1.85倍である。
- iOS arm64: 自前シェル、エンジンなし（[gecko.md](gecko.md)）。軽量化はパッチとprefs（content process 2、タブアンロード、キャッシュ制限等）と裏タブ解放・軽量モード・凍結で行う。実機未検証。
- Android arm64: エンジンなし（シェルのみ）。APK 1,018,108 bytes、`libxul.so`・`omni.ja`・`libtor.so`なし。
- デスクトップ: エンジンなし（シェルのみ＋PC版UI、軽量プロファイル含む）。対象ごとの状態は[gecko.md](gecko.md)に記録する。
- Linux Firefox本体: 状態は[gecko.md](gecko.md)の表に書く。Linuxはエンジンなし（シェルのみ）である。

## パッチ25件（patches/gecko/）

`0001`〜`0018`、`0020`〜`0026`の25件（`0019`は欠番）。対象ごとの状態は[gecko.md](gecko.md)の表のとおりで、SpiderMonkey js shellはパッチ25件適用後ソースからビルドした実体がある。

- `0001`〜`0015`: テレメトリ・discovery・shield・normandy・getAddonsキャッシュ・systemAddon更新OFF、対象別mozconfig（Linux/js: -O2＋thin LTO、Android/iOS: -Os＋cross LTO、strip、crashreporter/updater/tests/debug無効）、SpiderMonkey JIT/GCしきい値、プロセス数、キャッシュ上限、jemalloc、SQLite、フォント、ネットワーク、拡張機能の署名必須OFF、Tor既定値
  - SpiderMonkey JIT: baselineしきい値100→50、Ion 1500→3000、trial-inlining 500→1000、baselineキュー8→4、Ion対象上限100k→50k bytecode、wasm Ionバッチ1100→700
  - SpiderMonkey GC: nursery上限64MB→16MB、割当しきい値27→16MB、mallocしきい値38→24MB、ヒープ成長率150→130、GC補助スレッド8→2、mem.max 1024MB
  - プロセス: processCount 8→2、webIsolated 4→2、prelaunch 3→1、sessionhistory viewers 2、entries 25
  - キャッシュ上限: メモリ32MB、ディスク128MB、media 64MB、mediaメモリ合計128MB、画像surfacecache約2GB→64MB、image.cache 20MB→8MB
  - jemallocチャンク再利用上限128MiB→16MiB、SQLiteページキャッシュ2MiB→512KiB、フォント単語キャッシュ10000→4000件
  - ネットワーク: 最大接続900→256、per-server 6→4、投機接続20→6、DNSキャッシュ800件/120秒、プリフェッチOFF
  - 拡張機能: 署名必須OFF、autoDisableScopes 0（ストア/ファイル直接追加のため）
  - Tor既定値: socks_remote_dns ON、.onion遮断OFF（proxyはトグルまでOFF）
- `0016`〜`0018`、`0020`〜`0021`: iOS 15向け（デプロイメントターゲット、子プロセス、JIT、ツールチェーン、libc++）
- `0022`〜`0026`: sm-nojitの162.0移植版。sm-nojitはBaccus作者が以前に作り、未公開だった独自開発物で、原版（Firefox ESR 153.9向け、`patches/gecko/sm-nojit/original/`、改変なし）と移植版を区別して同梱する。詳細は[gecko.md](gecko.md)と`patches/gecko/sm-nojit/README.md`。設定「プライバシー」のTorのすぐ下の「JITオフ」（既定OFF、再起動後に反映）で新ノーJIT層へ切り替える。

## 実測（SpiderMonkey単体）

パッチ15件適用後ソースでの実測。パッチ25件適用後のjs shellは39,334,016 bytes、新層はcpp-interp比micro幾何平均1.63倍・Octane系幾何平均1.85倍、子プロセス最大RSS 18,968KB（単回計測）である。

- js shell strip版39,103,592 bytes。起動24〜26ms、最大RSS 18〜19MB。
- ベンチ全体276〜299ms、最大RSS 70MB。nursery上限64MBと16MBで速度差なし（wall 282〜291ms対285〜289ms）。
- ブラウザ全体の既存実測（Linux、公式Firefox 162.0ビルド＋軽量プロファイル）: 起動992ms、メモリ365MB。既定1,582ms、406MB。自前ビルド実体での再測定は未実施。
- パッチの起動時間・スクロール・ページ表示への実効果は未実測である。JITオフ時の速度はSpiderMonkey単体の上記実測のみで、メモリは子プロセス最大RSS 18,968KB（単回計測）である。

## 部品表

| 部品 | 実施 | 見送り理由 |
|---|---|---|
| メモリアロケータ（mozjemalloc） | チャンク再利用上限128→16MiB | 置換不可（全域依存）。MALLOC_CONFは無効 |
| 文字列/ハッシュ/ベクタ（mfbt等） | 変更なし | 置換不可（ABI・全域依存、最適化済み） |
| 画像デコーダ（libpng/libjpeg-turbo/libwebp/AVIF/GIF/JXL） | キャッシュ上限・デコード単位 | 現行版＋SIMD済み。置換は互換性・セキュリティ更新を壊す |
| メディアコーデック・音声（ffvpx/libvpx/opus/vorbis/cubeb） | mediaキャッシュ上限 | 置換見送り |
| フォント整形（harfbuzz/graphite2/cairo/skia） | 単語キャッシュ上限、font loader遅延短縮 | 置換見送り |
| ICU | 変更なし | データ削減済み。ロケール削減はIntl互換性を壊す |
| 圧縮（zlib/zstd/brotli） | 変更なし | 全て現行。置換は未検証・互換リスク |
| 暗号・TLS・証明書（NSS） | 変更なし | 置換不可（証明書検証・互換性） |
| SQLite | ページキャッシュ512KiB | 置換見送り。page_size変更は暗号化DBと結合 |
| ネットワーク（HTTP/2・HTTP/3） | 接続プール・投機接続・DNSキャッシュ調整 | 置換不可 |
| 描画（WebRender/SWGL） | GPU描画既定維持 | 置換不可。ソフトウェア強制は重くなるため不採用 |
| DOM・レイアウト・スタイル | プロセス数・sessionhistory上限 | ホットパス書き換えは互換性リスク大 |
| イベント処理 | 変更なし | 未実測の書き換えは重くなる危険 |
| 起動時初期化 | prelaunch削減、送信・推薦系OFF | 実施済み |
| 拡張機能ホスト・注入経路 | 署名必須OFF、autoDisableScopes 0 | 注入経路書き換えは互換性のため見送り |
| SpiderMonkey GC/JIT | しきい値・キュー・上限調整、実測済み | インタプリタしきい値は維持 |
| テレメトリ等送信系 | unified OFF、mozconfigで空設定 | 実施済み |

## 手順

```sh
sh scripts/fetch-gecko.sh
sh scripts/apply-gecko-patches.sh <source-dir>
sh scripts/verify-gecko-patches.sh <source-dir>
sh scripts/build-gecko.sh js
```
