# 全プラットフォーム同期メモ（iOS基準）

対象: Android / iOS / Windows / macOS / Linux / Phosh / PocketMarketOS。全バイナリに同じ変更を適用する。Androidは前回ビルド成功版（Tor・基本部分成功済み）をベースに差分だけ入れる。PocketMarketOSのみスマホUIそのまま（検索欄を伸ばさない）。PC系はスマホ版の丸いタスクバー＋サイドバーをそのまま載せ検索欄だけ伸ばす。
共通: バージョン1.0固定。アプリ内・設定・コードコメントにポエム／無駄な説明を入れない。説明は簡潔のみ。機能は消さない。ログ機能はいじらない（クラッシュ画面「ログをコピー」、OKでUIへ、製品版にも残す）。Gecko初期化失敗でもUI表示・クラッシュしない。

## エンジン・基本
- Gecko 162.0自前ソースビルド＋Baccusパッチ＋sm-nojit（ユーザー独自）。公式既製エンジン・Reynard配布バイナリを残さない。魔改造パッチ0041〜0047含む（malloc zone上限、DevTools既定OFF、sqlite usable_size、allocator委譲、子プロセス捕捉、xpc trap除去、retain）。
- 既定UA: AppleWebKit形式＋iPhone OS 18_7、末尾 `Firefox/162.0 Baccus/1.0`。既定スマホ表示、PC表示ボタン時のみPC UA・PC表示。Tor ON時RFPでPC UAに化けないようセッションUA明示優先。
- Tor内蔵（静的リンク、既定OFF、基本設定、表示は「接続済み／未接続」のみ）。ONで実際にTor経由（.onion含む）。JITオフはTorのすぐ下。
- 検索エンジン19種＋カスタムURL（%s）。home://page（タイトルHome Page、ファビコンは白背景アプリアイコン、透過ロゴのみ大きく、文字・編集ボタンなし）。
- Welcome: 初回のみ＋About Baccusで再表示、スワイプ、最後「始める！」でホーム。GitHubボタンはAbout内、アプリ内で開く。

## UI・バー・サイドバー
- 白ベース、浮いてる感じ、Safari並みコンパクト。検索バー影なし・「検索または…」なし・高さ低め・横の青丸なし。サイト表示中はタップまでドメインのみ。進捗バーはツールバー範囲内。
- ボタン色: サイドバー・戻る・進む・再読み込み・タブ・固定ボタン全て同じ灰色が既定（baccus.style.buttonColor、未設定=灰色）。設定「見た目＞ボタン色」で全ボタン色変更可（灰色/黒/青/緑/オレンジ/紫/ピンク/赤）。
- バー上下配置（baccus.style.position top/bottom）。細かいカスタム: 高さ38-56、角丸0-28、余白0-20、不透明度0.6-1.0、枠線ON/OFF、枠線太さ0-4（baccus.style.borderWidth）、バー幅50-100%（baccus.style.width）、バー形 丸/ピル/四角/直角（baccus.style.shape）、影0-20（baccus.style.shadow、既定0）、アイコンサイズ18-28、アイコンの線 細い/標準/太い、密度 コンパクト/標準/大きめ、アクセントカラー、スタイルプリセット（フローティング/フラット/コンパクト/下部バー/上部バー/Orion風/Firefox風/Cake風）、スタイルテンプレート。
- サイドバー: ロゴ・アプリ名・バージョンなし、横スクロールなし縦積み、一番下My、灰色縦線なし、ツールバー重なりなし、キーボード表示中は位置を上げる。幅240-380（baccus.sidebar.width）、角丸0-32（baccus.sidebar.radius）、不透明度30-100（baccus.sidebar.opacity）。項目の表示・並び順設定可。Myスクロール: 下端アンカーはタブ一覧のみ、My/ブックマーク/履歴/拡張機能/ダウンロードは先頭表示、再タップで位置保持、キーボード出入りで飛ばない。
- 3点ボタン廃止（設定も削除）。My（YouTube初期アイコン風文字アイコン）に好きな機能を追加・削除・並び替え、タブ一覧機能も可。空いたバー場所はRSS/好きなサイト固定表示（固定ボタン最大4件、設定画面で設定）。
- タブ一覧: Onion Browser式横長棒（ファビコン実読み込み、タイトル、×）、「表示中」なし、開いているタブ太枠、一定数超でスクロール、右→左削除、左→右バックグラウンド停止、「新しいタブ」最下部。タブ一覧ボタン既定非配置。検索部分スワイプでタブ切替・新規タブ。ツールバー位置に合わせてサイドバー・My並びも上下反転。
- 設定: 基本と「カスタム」分離、全機能はカスタムへ。カスタム機能はジャンル別折りたたみ＋検索、出典名・番号なし。一覧時の矢印位置=タップ時。日本語かなキーボードが英語フリックにならない。ツールバー以外タップでキーボードを閉じる。起動ロゴ縦長拡大なし。
- アイコン: 拡張機能=パズル、設定=歯車、スタイル/テーマ=筆、再読み込み=↻。絵文字でなく同太さ描画。アプリアイコン既定ホワイト、テーマと個別選択。

## テーマ・カスタム画像
- テーマ24種＋カスタム写真。写真はホーム・バー・サイドバー・設定に反映。適用前編集画面（見た目＞写真を編集）: プレビュー付き、拡大50-300%（baccus.theme.photo.scale）、透明度10-100%（opacity）、横位置-200〜200（offsetX）、縦位置-200〜200（offsetY）、回転-180〜180（rotation）、彩度0-200（saturation、適用時に焼き込み）、コントラスト50-150（contrast、焼き込み）、オーバーレイ0-80、ぼかし0-24、明るさ-50〜50。適用ボタンで保存・即反映。壁紙設定（写真・オーバーレイ・ぼかし・明るさ）も同じキーを使う。
- ホームウィジェット（サイト/ニュース/RSS）は最初空、設定で細かく設定可。

## 設定zip書き出し・読み込み
- 設定＞見た目＞「設定をzipで書き出す」「設定zipを読み込む」。
- zip中身: settings.json（{app:Baccus, version:1.0, kind:settings, defaults:{baccus.* と rf.f.* の全設定}}）、theme-photo.jpg（あれば）、userscripts/配下全ファイル。書き出し先はダウンロードフォルダ baccus-settings.zip＋共有シート。
- 読み込み: zip選択→settings.json検証→baccus.*/rf.f.*のみ復元（他キーは無視）→写真・ユーザースクリプト復元（../含むパス拒否）→Gecko prefs・テーマ・スタイル即反映。失敗時は「読み込めませんでした」。
- 全プラットフォームで同じzip形式・同じキー名を使う（相互読み込み可にする）。

## ジェスチャ
- 既定: 左から右=戻る、右から左=進む。他はなし。
- 細かい領域分割: 左・上／左・下／右・上／右・下／上・左／上・右／下・左／下・右／中央（2本指）。例: 左上半分→右でサイドバー、左下半分→右で戻る、等を領域ごとに別動作。細分キー未設定時は親領域（left/right/top/bottom）設定にフォールバック、さらに既定。
- 保存キー: baccus.gesture.<zone>.<dir>（dir=right/left/down/up）。zone名は上記英字（leftUpper等、center）。
- 動作: なし/戻る/進む/サイドバー/タブ一覧/新しいタブ/タブを閉じる/再読み込み/設定＋カスタム機能全444件（検索付き一覧から選択、保存値 feature:<key>、実行はカスタム機能アクションと同じ）。
- 設定画面: 画面が分割された状態をそのまま表示し、各部分に「→動作 ←動作 ↓動作 ↑動作」を簡潔表示。タップ→方向→動作。説明文・ポエムなし。
- 実行: 端スワイプ24pt以上、開始位置で上下/左右半分判定。中央は2本指パン40pt以上で方向判定。振動設定ONで振動。

## 画面分割（Baccus内）
- レイアウト: 左右/上下/四分割/オフ（win01）、比率（win02、15-85%）、角丸（win04）。設定変更で閉じない（表示中は再配置、オフで閉じる、四分割⇔二分割で面を増減）。
- 四分割は追加2面＋主面＋分割面の計4面。各面にアドレス欄・閉じるボタン・独立セッション。回転・キーボード・レイアウト変更で再配置。バー・サイドバーは分割面より前面。
- win17連携: リンクを分割側で開く/同期スクロール/両方/オフ。リンクタップで分割を開いてそこで表示。同期スクロールは分割側へscrollTo。
- 分割操作（split05）: 解除/分割する、分割側で現在のページ。win06新規タブ＋分割、win07ウィンドウ一覧。

## PiP（作り直し）
- PiPボタンで選択: 動画PiP／ウィンドウPiP／バックグラウンド再生。
- 動画PiP: ページ内videoに requestPictureInPicture（webkitSetPresentationModeフォールバック）。他アプリでも使える形。
- ウィンドウPiP: PCウィンドウ風フローティング面（何でも表示可、現在ページを独立セッションで開く）。ヘッダドラッグで移動、右下グリップで自由サイズ変更（最小160x120）、位置ロック（ピン）、サイズロック（鍵）、全画面切替（元の位置・サイズ復元）、閉じる。画面外に出ない。
- バックグラウンド再生: 音声セッション再生カテゴリ有効化、ページのhidden/visibilityStateを可視固定、visibilitychange遮断、動画再生継続。Webアプリのバックグラウンド維持にも使う。

## カスタム機能444件
- 44ジャンル444件、機能削除なし。READMEでは「カスタム機能」と書き444と書かない。起動時に全部読み込まず静的ファイル拡張形式で後読み込み。UIはcore/ui分離、UI拡張フレームワーク＋example、テーマも拡張形式、ユーザースクリプト＋テンプレート（スクリプト6・スタイル6）。
- datasetのみだった8件を実効果化: win17（分割連携・同期スクロール）、share202（新規/背景/プライベートで開く）、sec15（外部プロトコル確認ダイアログ）、media205（画質で最大幅＋source選択）、img14（JPEG/PNG変換保存）、indev04（ペン/視線/スイッチ/ゲームパッド等の入力支援表示・検出）、geo11（位置取得しタイムゾーン・言語と保存）、print11（PDF編集/注釈/検索/共有モード）。
- 残り: 選択型81件の選択肢一部未結線、アラート/一覧のみ（pw16/pw17、pw05漏洩確認、print16、pay04、shot05等）、ページJSライブ更新、Gecko pref到達確認。全444件をsimulator目視→修正→再目視で潰す（進行中、未完了と正直に報告）。

## 拡張機能
- Firefox・Chrome・Opera・Safari全対応。ファイル追加とサイト/ストア追加の両対応。各ストア詳細ページで「Baccusに追加」表示（ネイティブ浮遊ボタン＋ページ内ボタン書き換え）→裏でダウンロード→インストール→有効化まで完結。ストア導線表示はFirefoxのみ（Chrome/Opera/Safariは手動遷移時のみボタン）。
- 取得: Firefox=AMO API v5、Chrome=clients2 crx、Opera=addons.opera.com download。Safariは注意書きなし・ファイルベース（ストア取得は未実装、ファイルピッカー）。
- インストール即時有効化: 配置後、稼働中Geckoへ GeckoView:WebExtension:Install を送りEnableまで行う（配置のみで有効化済みと表示しない）。manifest変換: MV3 service_worker→background.scripts、action正規化、options_page→options_ui、DNR上限、権限ホワイトリスト、gecko ID生成、safari設定削除。AdGuard含め実際に効くこと（未検証）。
- タップで設定ページ優先、なければポップアップ。長押しで設定/ポップアップ/有効無効/権限/削除。page_action・sidebar_actionは未対応。
- ダウンロード欄に拡張ファイルを入れない。拡張ファイルは内部（BaccusExtensions）で処理し、ダウンロード経由でも内部へ移動してからインストール。
- ファイルアプリからBaccusフォルダに入れられる（Documents共有ON、LSSupportsOpeningDocumentsInPlace）。フォルダ: BaccusDownloads/Download/BaccusExtensions/BaccusPDFを起動時に作成。ダウンロードフォルダ閲覧・内部ファイル操作可。対応拡張子 .xpi/.crx/.zip/.baccus-ext/.nex、外部アプリから開く経路も同じ＋security-scoped対応。

## その他確定事項
- ftp://実接続・一覧・ダウンロード（匿名/認証/パッシブ、Tor ON時はTor経由）。PDF読み書き。DNS（DoH 8種＋カスタム、Tor ON時はTor経由強制）。
- PWA対応（manifest読取、ホーム追加、別ウィンドウ等）。
- 命名: Baccus-v1.0-<platform>-<arch>.拡張子（PocketMarketOSのみ Baccus-v1.0-PocketMarketOS-<arch>）。最終受け渡し arm64 IPA・arm64 APK・ソースzip・バイナリxz。ソースは純粋コードのみ、README系統と権利表記のみ許可。READMEは完成品として書く（途中経過表現・テスト記述・Reynard段落・444表記なし、冒頭はアプリアイコン画像、meowクレジット1行）。
- iOS arm/arm64eはGeckoソースビルド不可（理由は報告のみ、ソース/zipに書かない）。
- 検証: iOS 15.8.2 iPhone 7とAndroidは実機、それ以外はこちらでテスト。測れるものは実測数値、誇張しない。未検証は未検証と書く。

## 2026-12-19 追加（5指摘対応、iOS基準）

### 同期（Wi-Fi / Bluetooth、クラウドなし）
- MultipeerConnectivity、serviceType `baccus-sync`、MCSession encryptionRequired。同じWi-Fi内はBonjour `_baccus-sync._tcp`/`_udp`、Bluetoothでも発見・接続。Info.plist: NSLocalNetworkUsageDescription「同期」、NSBluetoothAlwaysUsageDescription「同期」、NSBonjourServices。
- ペアリング: 設定「同期・入力＞同期」。QR表示（`baccus-sync://pair?code=<32hex>`、CIQRCodeGenerator）、QR読み取り（AVCaptureMetadataOutput QR）、コード手入力。秘密はKeychain service `app.kyrokage-ame.baccus.sync` account `pairing`。招待・受諾は秘密一致時のみ（discoveryInfo/contextに秘密）。
- 暗号化: PBKDF2-HMAC-SHA256 120,000回、salt16/iv12、AES-GCM（CCCryptorGCM）、tag16、先頭マジック `BCS1`。ペイロードJSON: bookmarks、history、tabs、passwords、settings、themePhoto(base64)、time。
- マージ: bookmarks/historyはURL和集合、passwordsはhost+username和集合（新しい方優先）、settingsは時刻が新しい方を採用、相手タブは `baccus.sync.remoteTabs` に保存し同期画面「相手のタブ」から開く。
- キー: `baccus.sync.enabled`（既定OFF）、`baccus.sync.bookmarks/history/tabs/passwords/settings`（既定ON、テーマはsettingsと共通）、`baccus.sync.lastTime`、`baccus.sync.remoteTabs`。接続時・60秒間隔・ページ読み込み完了時に送信。「今すぐ同期」ボタンあり。
- 他プラットフォーム: AndroidはNearby Connections/Wi-Fi Direct+Bluetooth、PCはmDNS+Bluetoothで同じservice名・同じ暗号化ペイロード・同じキー・同じマージ規則を実装すること。クラウド/WebDAVは使わない。

### パスワード・自動入力
- 保管庫: Keychain service `app.kyrokage-ame.baccus.passwords` account `vault`（JSON配列 id/host/username/password）、カードは service `app.kyrokage-ame.baccus.cards` account `vault`（id/label/number/exp/cvc/name）。フォールバック `baccus.passwords.fallback`。
- 画面: 設定「同期・入力＞パスワード」。保存済み一覧（表示/入力/コピーは生体認証ゲート）、追加、削除、カード追加/削除/入力、自動入力ON/OFF `baccus.password.autofill`（既定ON）、生体認証保護 `baccus.password.biometric`（既定ON）、キーチェーン登録、Bitwarden/1Password/iOSパスワード導線（`bitwarden://`/`onepassword://`、開けなければ vault.bitwarden.com / my.1password.com）。
- 自動入力: ページ読み込み完了時、ホスト一致する保存済みを生体認証後にJS注入（autocomplete属性・type・name/id判定、input/changeイベント発火）。カードも同様（cc-number等）。
- ASCredentialIdentityStoreへ実行時クラス解決で資格情報ID登録（リンク時依存なし）。entitlement `com.apple.developer.authentication-services.autofill-credential-provider` が無いとiOS標準AutoFill候補には出ない可能性あり（TrollStore配布で要実機確認）。

### DRM
- 確定: iOS自前Gecko 162.0にWidevine/FairPlay CDMが無く、EME必須サービス（Netflix/Prime Video/Disney+/TVer/Hulu/U-NEXT/ABEMA）はGecko内で再生不可。prefsでは直らない（MOZ_EME_MODULES空、FairPlay実装なし、iOS向けWidevine CDM配布なし）。
- 代替: ホスト判定で初回のみ簡潔に案内（`baccus.drm.notified.<host>`）。「アプリで開く」はUniversal Links（UIApplicationOpenURLOptionUniversalLinksOnly）→失敗時SFSafariViewController。「Safariで開く」はSFSafariViewController（FairPlay EMEが効く経路）。「Baccusで開く」で従来通り。
- media prefs: mediasource/mp4/webm有効、autoplay既定0。EME/GMP prefsは入れない（効かないため）。
- sm-nojitモードでも案内・導線はシェル側なので壊れない。

### Web互換性
- 既定UA `Firefox/162.0 Baccus/1.0` 併記は維持。互換モード `baccus.compat.enabled`（既定ON、設定「同期・入力＞互換モード」）。
- ページ読み込み完了時に互換JS注入: navigator.userAgentData（brands Firefox 162/Baccus 1、mobile、platform iOS、getHighEntropyValues）、navigator.platform、maxTouchPoints補完。EME不在検出はDRM案内へ。
- Gecko prefs追加: dom.webnotifications.enabled、signon.rememberSignons、signon.autofillForms、extensions.formautofill.addresses/creditCards.enabled。privacy.resistFingerprintingはTor ON時のみtrue。
- 未実装として残る: サイト別ルールテーブル、ブロック検出＋自動回避ラダー、document_start注入（content script MAINワールド要検証）。

### 迷わなさ
- 設定「同期・入力」セクション（同期/パスワード/設定を検索/使い方/互換モード）をAboutの前に追加。
- 設定検索: 基本入口10件＋カスタム機能全件をタイトル・ジャンルで検索し遷移。
- 使い方ガイド10項目、簡潔な説明のみ。Welcome・検索バー文字ゼロ・3点廃止・サイドバーにロゴなしは維持。

### アップデート（GitHub Releases、サーバーなし）
- 普通のアップデートのみ。先行チャンネル表記は入れない。
- 設定「同期・入力＞アップデート」。更新方法 `baccus.update.mode`: `manual`（手動確認のみ、既定）/`notify`（通知のみ）/`auto`（自動更新）/`off`（オフ）。通知 `baccus.update.notify`（既定オフ）。タップで切替。
- 確認: GitHub API `repos/kyrokage-ame/Baccus/releases/latest`、iOS用 `.ipa` アセットを選ぶ。`baccus.update.lastTag` に記録。
- 適用: Documents/BaccusUpdatesへダウンロード、GitHub asset digest（sha256）と照合、不一致なら破棄。前回分は `previous.ipa` に退避し「前版に戻す」で共有シートから再適用（ロールバック）。iOSはTrollStore前提のため最終インストールは共有シート経由（アプリ内無言インストールは不可）。AndroidはAPKをPackageInstaller、PC/Phosh/PocketMarketOSは各パッケージ形式を同じReleasesから取得し置換・再起動、という形で各OSに合わせる。
- 自動化: `.github/workflows/security-update.yml`（毎日、Mozilla版確認 `scripts/check_mozilla_security.py`、新版あればIssue作成）、`release.yml`（全OSマトリクスビルド、SHA256SUMS、Releases公開）、`combo-test.yml`。GitHubへはソース663ファイルをpush済み。`.github/workflows/` 5件はGitHub Appの権限不足（403）で未push。

### バグ報告・組み合わせテスト
- 設定「同期・入力＞バグ報告」。GitHub Issue作成URLへ匿名化環境情報（版/Gecko/iOS/機種/Tor/JIT/互換/同期/カスタム機能キー数/拡張数/更新方法）付きで送る。URL・履歴・個人情報は含めない。環境情報コピー、再現情報コピー、ログコピー（既存機構を呼ぶだけ、ログ機能自体は変更なし）。
- `scripts/combo_test.py`: カスタム機能444件の読み手有無、Tor×JIT×拡張ストア4種+なし×OS7種=140組み合わせ、同期/パスワード/DRM代替/互換/更新/バグ報告/ガイド/設定検索の存在を検証しレポート出力。実測: features 444、missing readers 0、checks全ok。
- ページJS注入: bridgeをPageStopで先行注入、baccus-features.jsはconfig最新読み（cfg()）、CSS add即時反映、末尾click/media205/indev04/geo11/print11をwindow経由で有効化、click二重束縛ガード。
- 同期ペイロード除外: baccus.passwords.fallback、baccus.tor.httpsProxy*、baccus.lock.until、baccus.backup.last、baccus.ext.error.*。パスワード照合はusername/user両対応。

## 2026-12-19 追加（分割・拡張導線・DRM確定、iOS基準）

### 画面分割・拡張機能・カスタム機能結線
- 画面分割: 分割面だけでなくメイン面も縮小する（mainContentFrame）。左右は比率分、上下は比率分、四分割は左上1/4がメイン。バー・サイドバーは分割面より前面。
- page_action / sidebar_action: manifest変換で保持し、タップ時の優先順位は設定ページ＞ポップアップ（browser_action/action/page_action）＞サイドバーパネル。長押しメニューにも「ページポップアップを開く」「サイドバーパネルを開く」を出す。
- 拡張即時有効化: 配置のみで有効化済みと表示しない。稼働中Geckoへのインストール・有効化が確認できたものだけ有効表示にする。
- 結線: media212（イコライザ）、anim05（ページ遷移アニメーション）、print18（印刷品質）、input01（入力欄フォーカス）をShell.m / BCGeckoBackend.m / baccus-features.jsで実効果化。

### DRM確定と案内
- 確定: iOS GeckoはClearKeyのみ（libclearkey.dylib同梱済み）。Widevine / FairPlay CDMは無く、Netflix等の商用サービスはSafariでもアプリ誘導になる。opendrmはサーバー側スケッチで互換ではない。prefsでは直らない。
- 案内: 互換モードOFFでも出す。サービス単位キー `baccus.drm.notice.<service>`（netflix / primevideo / disneyplus / tver / hulu / unext / abema）。設定「同期・入力＞動画サービスの案内」で再表示できる。
- Amazonはパス判定: amazon.co.jp / amazon.com でも /gp/video・/gp/primevideo・/primevideo・/video/ 等の動画パスだけ案内し、買い物ページでは出さない。primevideo.comは常に対象。
- 文言: Safariで再生できる前提の文言は使わない。第一候補は「アプリで開く」（Universal Links、失敗時はアプリが見つからない旨とSafari選択肢）。次に「Safariで開く」「このまま見る」。
- Tor ON時は警告を足す: 地域判定で開けない場合があること、アプリやSafariで開くとTor経由にならないこと。
- presenter競合: 最前面まで辿り、表示中・遷移中・警告表示中は出さず既読にもしない（次回読み込みで再判定）。同時表示ガードあり。

### DRM共通コア（core/drm/）
- `core/drm/` に全OS・全アーキテクチャ共通のC99コア: ClearKey（JWK）、ChinaDRM形式（WisePlay）・Baccus DRMの包みライセンス、CENC（cenc/cbcs）復号、PSSH解析、AES-128・SHA-256/HMAC自前実装、GMP CDMセッション層（interface version 10相当）、manifest雛形。
- Widevine / PlayReady / FairPlayはプラットフォームCDM橋渡し専用として登録だけし、橋が無い環境ではWebへ広告しない。商用ライセンスはこのコアでは開けない。
- テスト: `scripts/drm_test.sh`（`scripts/drm_test.c`）。単体90/90、クロスコンパイル13/13。
- 残り: GMP接続（InitializeCdmModule_4等の入口・C++ vtableラッパー・各OSシェルでのGMPサービス登録）。未接続のため、現IPAで効くのは従来のClearKeyのみ。
- Android: OSのMediaDrm経由でWidevineを使う経路がある（iOSには無い）。Android側はその経路を前提にし、共通コアはClearKey / Baccus DRM / ChinaDRM形式を受け持つ。

### simulator手順メモ
- デバイス baccus（iPhone 13 mini、iOS 27.2）。操作は simbox-work/bin/xsim 経由。環境再起動後は bin/setup-sim.sh で権限復旧が要る。
- 負荷が高いとSpringBoardが間に合わず約90秒で停止する。X86SIM_MAX_LOAD=10x で start baccus --wait 方式（約9分でホーム到達の実績）。
- シェル差し替え時はLC_BUILD_VERSIONのplatformを2→7に書き換える（IPA自体は無改変）。simulatorから外部へ直接出られず、サイト表示はホスト側中継経由・描画はGecko。
- simulator新画面の目視・実機・DRM実再生は未検証のまま分けて報告する。simulator起動待ちで作業を止めない。

## 2026-12-19 追加（タブクラッシュ修正、iOS基準）

### 子プロセスbootstrap競合・JIT ptrace
- 子（Helper）の順序を「BCGeckoChildMainでraw XPCハンドラ設置→ping」に変更。ping受信で親が即bootstrapを送るため、旧順序（ping→ハンドラ設置）ではbootstrapがNSXPC内部ハンドラに食われて接続が落ち、`Failed to launch tab subprocess` になっていた（実機iOS 15.8.2ログで確定した競合）。
- Helperが `NSExtensionContext` を保持するよう変更（request assertion維持）。
- JIT用ptraceヘルパー（ts_ptrace_jit）は既定OFF。`baccus.jit.ptrace`（NSUserDefaults、既定false）で有効化。OFF時は子へ即座にJIT不可を報告し、子はJIT無効（sm-nojit経路）で初期化する。実機ログでptrace停止中に子が死んでいたため。未検証: 実機でタブが生きるか、jetsam説。
- 他プラットフォーム: 子プロセス起動でping相当の合図より先にbootstrap受信ハンドラを設置すること。JIT ptrace相当は既定OFFとし設定でのみ有効化。

## 2026-12-19 タブ子プロセス死亡と単一プロセス化（iOS）

- 実機 iPhone9,1 iOS 15.8.2: 親は stage=ready まで到達するが、タブ子プロセス（Helper）が起動後 859ms / 562ms で死に oop-frameloader-crashed / GeckoView:ContentKill。simulator iOS 27.2 では再現せず子は約17分55秒生存し example.com 表示。
- 死因は未確定。候補1: appex sandbox による親コンテナ（Library/Application Support/Baccus/Profile、Library/Caches/Baccus）とホストバンドル Frameworks 配下へのアクセス拒否（Documents 読み取りトークンのみでは不足）。候補2: appex jetsam（メモリ上限）kill。sandbox lockdown と JIT ptrace 無効はコード上死因から排除済み。
- 対処: 単一プロセス化。dom.ipc.processCount=0、browser.tabs.remote.autostart=false、webIsolated/extension/file/privilegedabout/privilegedmozilla/inference=0、fission.autostart=false。既存プロファイル対策として起動前に user.js 末尾へ同設定を追記（BCGecko.m BCPrepareEnvironment）。Shell.m BCBuildGeckoPrefs と BCGecko.m BCLightweightPrefs の両方に設定。BCGeckoBackend.m の processCount=1 上書きは 0 に修正（repo 反映済み、次回ビルドで IPA に入る。SetDefaultPrefs は listener 未登録で破棄されるため現 IPA でも実効は user.js 側）。
- prefs だけでは子が止まらないことを simulator で確認: chrome/geckoview/content/geckoview.js createBrowser が remote="true" / maychangeremoteness="true" / remoteType を直書き。remote="false"、maychangeremoteness="false"、remoteType 属性削除に変更して IPA に反映（エンジン chrome 側パッチとして全プラットフォームの GeckoView 系に同等適用が必要。Android 等で単一プロセス化するかは各プラットフォームで要判断、タブクラッシュ隔離は失われる）。
- IPA: Baccus-v1.0-ios-arm64.ipa 82,768,712 bytes sha256 676f5be15a19ad3ac708bed35d8724cd671cdef45ec89a3f18af810cdfd474ba。バージョン1.0、ログ機能変更なし、GitHub 未書き込み。simulator での in-process 表示確認と実機確認は未完了。
- 続報: remote="false" では hasAttribute 判定のため子が立った。属性削除で子0件になったが processCount=0 では NS_ERROR_CONTENT_BLOCKED で真っ白。processCount=1 に戻し属性削除を維持した版を再ビルド（82,768,153 bytes、sha256 d1e16e025ba6434dfe3788cf84eee3654ccc1685b29b6628b467cecbb9865fee、パッチ0048として patches/gecko/ に保存）。simulator・実機確認は未完了のまま受け渡し。
- 続報2: in-process読み込みブロックの真因は e10s 強制。Gecko は MOZ_FORCE_DISABLE_E10S=1 が無いと BrowserTabsRemoteAutostart が常に true で、browser.tabs.remote.autostart=false では切れない。BCPrepareEnvironment で MOZ_FORCE_DISABLE_E10S=1 / MOZ_FORCE_DISABLE_FISSION=1 を設定して解消。simulator確認: child started 0件・children=[]、home/example.com表示、NS_ERROR_CONTENT_BLOCKED 0件、file⇔web遷移成功、内蔵Tor Bootstrapped 100%（既存プロファイルでTor ON状態、トグル操作自体は未確認）。
- session-held ガード修正: クラッシュ画面OKで BCStartupAllowSessionOpen＋現在のタブ再表示。従来はOKで画面を隠すだけで backend ensureOpen blocked が残り、Tor操作も含めページ表示が解除されなかった。
- IPA: 82,768,741 bytes sha256 41e8a7034d7b90bfc7b7f73656960fd77ac0d1ce38904da2de774417f5687690。実機確認は未実施。

## 2026-12-19 実機Google表示後の修正（iOS基準、全プラットフォーム適用）

- UA: 既定スマホUAから FxiOS/162.0 を削除。実測（Google応答、ja-JP各2回）現行216,850 bytes平均 / 除去版217,389 bytes平均、どちらも新スマホ表示（古い表示約32KBではない）。Firefox/162.0 Baccus/1.0 併記は維持。新UA: Mozilla/5.0 (iPhone; CPU iPhone OS 18_7 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Mobile/15E148 Safari/605.1.15 Firefox/162.0 Baccus/1.0
- 色にじみ真因確定: カスタム機能 blurTheme（テーマスタイル）既定値「ブラー＋ネオン」が全ページに a{color:#0ff;text-shadow} button{box-shadow:#f0f} を注入していた。既定値を「標準」に変更（features.json / packs / core/src/features_table.c / Android・desktop複製すべて）。機能自体は残す。保存済み値がある端末は設定で「標準」に戻す必要あり。
- Myボタン画像: 設定「見た目」に Myボタン画像（写真選択・編集画面で位置/拡大調整・丸切り抜き保存 Documents/baccus-my-icon.png）/ Myボタン画像を削除 / Myボタン画像サイズ（baccus.my.iconSize、16-48、既定22）追加。サイドバー一番下ボタンに即反映、未設定時は従来の円+M。設定zipに my-icon.png として含め、読み込みで復元。サイズは baccus.* キーとして settings.json に入る。
- 設定画面折りたたみ: 13セクションすべて初期は畳んだ状態、ヘッダータップで開閉（行番号・導線は不変）。設定検索・カスタム機能入口はセクション展開後に従来通り。
- Tor ON実機クラッシュ: 真因候補確定級。tor.a の map_anon が呼ぶ minherit シムが実機で生 syscall(250) を実行し、許容外errnoで Tor が assert abort する経路だった（simulatorは成功偽装で未実行）。minherit は無条件 return 0 に変更。加えて起動マーカー baccus.tor.starting で、Tor起動直後に落ちた場合は次回起動でTor自動開始を止め enabled も落とす（クラッシュループ防止、20秒生存またはbootstrap完了でマーカー解除）。
- ポップアップ確認: GeckoView:Prompt type=popup は確認ダイアログを出さず即許可し、新規タブで開く（target=_blank と同挙動）。redirect は従来通り確認。
- sm-nojit: 単一プロセス＋iOS既定 main_process_disable_jit=true のため、JITオフ設定ON/OFFにかかわらず常時 portable baseline（sm-nojit）経路。トグルON時は javascript.options.disable_jit が user.js 経由で届き、MOZ_JS_NOJIT_TIER=1 も設定。起動ログに jitOff/disable_jit を記録。匿名レポートのキー誤り baccus.jit.disabled を baccus.jit.off に修正。
- 軽量化: BCFeatureForKey を辞書索引化（444件線形探索→O(1)）、BCTheme キャッシュ、機能スライダー副作用を200msデバウンス集約（従来はドラッグ毎に prefs全再構築+user.js書込+57.8KB JS再注入）、user.js は内容不変なら書かない、features.js は style/dataset 差分更新と MutationObserver 関連ノード判定（a/input/video等を含む追加のみ applyAll）。
