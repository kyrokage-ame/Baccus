# Tor

[トップ](../README.md)

## 設定

- 場所: 基本設定（プライバシー）
- トグル: Tor ON/OFF、既定OFF
- Torのすぐ下に「JITオフ」（既定OFF、再起動後に反映）。順序はTor→JITオフ→Tor状態。ONで`javascript.options.disable_jit`等を切り替え、sm-nojitの新ノーJIT層で実行する（[gecko.md](gecko.md)）
- SOCKS5: 127.0.0.1:9050
- コントロールポート: 127.0.0.1:9051（Android・デスクトップ）

## 状態表示

- iOS: 「接続済み」/「未接続」の2状態のみ表示する。
- Android: 「未接続」「接続中 %」「接続済み」「失敗」を表示する。
- デスクトップ: 「未接続」「接続中」「接続済み」「失敗」を表示する。

## プラットフォームごとの経路

- Android: tor-android 0.4.9.18.1のlibtor.soとGeoIP（geoip/geoip6）をAPKに同梱。ONでSOCKS5 127.0.0.1:9050を起動し、Geckoのプロキシ設定に接続する。ページ通信とDNSはTor経由で、.onionも開ける。接続完了前に開こうとしたページは接続後に自動で開き、未接続の間は通常通信へ漏らさない。
- デスクトップ: Tor Project公式expert bundle 16.0.4（Tor 0.4.9.18）を対象ごとに同梱（windows-aarch64はx64版、実機）。プラガブルトランスポートを同梱し、ブリッジ接続と直接接続に対応する。ページ通信とDNSはTor経由。
- iOS: Tor静的ライブラリを自前シェルにリンク済みで、ONでアプリ内スレッドにSOCKS5 127.0.0.1:9050を起動する。Geckoのプロキシ設定（`network.proxy.socks`等、リモートDNS有効）に接続し、ページ通信・DNS・.onionもTor経由になる。拡張機能取得、RSS・ニュース、ファビコン等のネイティブ取得分もTor経由になる。ライセンス表示はアプリ内`TorNotice.txt`に同梱。

## コアとprefs

- `core/src/baccus_ext.c`: Tor状態管理、SOCKS5 greeting/CONNECT生成、bootstrap進捗解析、コントロールコマンド生成。
- `patches/gecko/0005-baccus-tor.patch`: SOCKS5プロキシ、リモートDNS、.onion許可、フィンガープリント対策、ファーストパーティ分離、WebRTC無効、位置情報無効、ディスクキャッシュ無効のprefs。

