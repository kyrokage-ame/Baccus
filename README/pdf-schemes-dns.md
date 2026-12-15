# PDF・特殊スキーム・DNS

[トップ](../README.md)

## PDF

- Android・デスクトップ: 内蔵pdf.jsを有効化（`pdfjs.disabled=false`）。表示、ページ移動、検索、拡大縮小、注釈、フォーム入力、保存はpdf.jsの機能。AndroidはMyの「PDFを開く」でファイル選択、ダウンロード一覧から開く、PDF intent受付に対応する。
- iOS: Gecko内蔵pdf.js（`pdfjs.disabled=false`）で表示する。設定とMyの「PDFを開く」でドキュメントピッカーから取り込み、Documents/BaccusPDF/へコピーして表示する。表示、フォーム入力、保存はpdf.jsの機能。
- 実機での表示・注釈保存は未検証。

## 特殊スキーム対応表

| スキーム | Android | iOS | デスクトップ |
|---|---|---|---|
| http/https/file/data/blob/view-source/about等 | Gecko | Gecko | Gecko |
| ftp | 自前クライアント（匿名/認証、EPSV→PASV、MLSD→LIST一覧、RETRダウンロード） | 自前クライアント＋ネイティブ一覧画面 | 拡張機能ハンドラで案内＋コピー＋外部アプリ |
| ftps | AUTH TLS実装 | 未対応（表示） | ftpと同じ案内 |
| gopher | 自前クライアント（メニュー/テキスト/検索/ダウンロード） | 自前クライアント＋ネイティブ一覧画面 | 拡張機能ハンドラで案内 |
| ipfs/ipns/dweb | ゲートウェイへ書き換え＋通知 | 同左 | ゲートウェイへ遷移 |
| tel/sms/mailto/geo/magnet/ssh/irc/xmpp/sip/market/news等 | 確認後に外部アプリ | 確認後に外部アプリ | 外部ハンドラ設定＋警告 |
| intent | 外部アプリ、失敗時フォールバックURL | 外部扱い | 外部扱い |
| urn | 検索へ | 検索へ | エンジン/外部 |
| ws/wss/mid/cid | 開けない旨を表示 | 同左 | エンジン |
| 未知スキーム | 確認後に外部アプリ | 外部確認 | エンジン/外部 |

- iOSはページ内ftpリンクの横取り未対応（My・サイドバーの入力から開く）。
- FTP/Gopher実サーバー接続は未検証。

## DNS設定

- 基本設定内「DNS設定」: 方式（システムDNS／DoH優先／DoHのみ）、プロバイダ（Cloudflare/Google/Quad9/AdGuard/Control D/Mullvad/NextDNS/カスタム）、カスタムDoH URL、DoT、キャッシュクリア。
- Android・デスクトップの結線: `network.trr.mode`（システム=5、優先=2、のみ=3）、`network.trr.uri`、`network.trr.custom_uri`。Androidは実行中にも即時反映、デスクトップはプロファイル既定値＋Firefox標準設定。
- iOS: 自前シェルがGeckoの`network.trr.mode`/`network.trr.uri`等へ反映する。DoTはホスト名コピーとiOS設定への導線のみ。
- Tor ON時はDNSもTor経由になる構成（Android・デスクトップは`network.trr.mode=5`に強制、iOSはGeckoプロキシのリモートDNS）。実効性は未検証（[tor.md](tor.md)）。
- DNS over TLS: プロバイダのDoTホスト名表示とOS設定への導線のみ。アプリ内DoT解決は未実装。
- DNS切替の実効性は実機未検証。
