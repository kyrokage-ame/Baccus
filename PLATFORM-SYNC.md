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
- サイドバー: ロゴ・アプリ名・バージョンなし、横スクロールなし縦積み、一番下My、灰色縦線なし、ツールバー重なりなし、キーボード表示中は位置を上げる。幅240-380（baccus.sidebar.width）、角丸0-32（baccus.sidebar.radius）、不透明度30-100（baccus.sidebar.opacity）。項目の表示・並び順設定可。Myスクロール: バー下配置時は全セクション下端アンカー（内容が短ければ下寄せ、タブ/拡張機能/Myは初期位置も下端、ブックマーク/履歴/ダウンロードは初期位置先頭）、バー上配置時は上寄せ。拡張機能だけ上に行くのは不具合。再タップで位置保持、キーボード出入りで飛ばない。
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
- Firefox・Chrome・Opera・Safari全対応。ファイル追加とサイト/ストア追加の両対応。各ストア詳細ページの既存追加ボタン（「Firefoxをダウンロードして拡張機能を入手」「パソコンでのみ利用可能」等の案内要素含む）を「Baccusに追加」に書き換える（新規ボタン・浮遊ボタン追加禁止、href除去で長押しリンクシートも出さない）→裏でダウンロード→インストール→有効化まで完結。ストア導線表示はFirefoxのみ（Chrome/Opera/Safariは手動遷移時のみボタン）。ストア別UA: AMO=Android Firefox、Chrome Web Store=Windows Chrome、Opera=Windows Chrome+OPR。ページ内遷移でストアに入ったらUA差し替え＋1回再読み込み、離れたら通常UAへ戻す。注入は読み込み完了時＋URL変化時（SPA対応、再注入は再書き換えのみ）。
- 取得: Firefox=AMO API v5、Chrome=clients2 crx、Opera=addons.opera.com download。Safariは注意書きなし・ファイルベース（ストア取得は未実装、ファイルピッカー）。
- インストール即時有効化: 配置後、稼働中Geckoへ GeckoView:WebExtension:Install を送りEnableまで行う（配置のみで有効化済みと表示しない）。manifest変換: MV3 service_worker→background.scripts、action正規化、options_page→options_ui、DNR上限、権限ホワイトリスト、gecko ID生成、safari設定削除。AdGuard含め実際に効くこと（未検証）。
- タップで設定ページ優先、なければポップアップ（page_action含む）、なければsidebar_actionパネル。長押しで設定/ポップアップ/ページポップアップ/サイドバーパネル/有効無効/権限/削除。
- ファイルピッカー: 未宣言UTI（org.mozilla.xpi等）をピッカーの型一覧に入れると開く時に落ちるため、ピッカーはpublic.zip-archive/public.dataのみ。UTI自体はInfo.plistのUTExportedTypeDeclarationsでpublic.zip-archive/public.dataへ適合宣言（xpi/crx/baccus-ext/zip）。提示はアラート表示中・遷移中を避けて再試行。選択ファイルはsecurity-scoped対応でコピー。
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

## 2026-12-19 追加（blurTheme移行・アドレス欄フォーカス・注入ガード、iOS基準）

### blurTheme保存済み値の一度きり移行
- 背景: blurTheme既定値は「標準」に変更済みだが、旧既定「ブラー＋ネオン」や「ネオン」が保存済みの端末では色にじみが残っていた。手で戻す必要をなくすため一度きり移行を入れた。「ブラー」単独は意図的選択として残す。
- iOS: `BCMigrateBlurTheme()`（Shell.m、`BCRegisterDefaults()`から起動毎に呼ぶ）。保存先はNSUserDefaults `rf.f.blurTheme`、移行フラグ `baccus.migration.blurThemeStandard`。フラグ未設定時のみ「ネオン」「ブラー＋ネオン」を「標準」に書き換えてフラグを立てる。以後ユーザーがネオンを選び直せばそのまま残る。同期ペイロード/適用からは `baccus.migration.` を除外（他端末の移行を飛ばさないため）。設定zip読み込みでは、zipにフラグが無い旧zipの場合だけ移行を再実行する（移行後に意図的にネオンを選んで書き出したzipはフラグ入りなので保持）。
- Android: `FeatureStore.migrate()`。保存先はSharedPreferences `baccus` の `f.blurTheme`、フラグ `migration.blurThemeStandard`。同じ条件・同じ結果。
- desktop拡張: `background.js` の `getState()` と `settings.js` の `load()`。保存先は `browser.storage.local` の `features.blurTheme`、フラグ `migrationBlurThemeStandard`。同じ条件・同じ結果。
- core: 既定値は `core/src/features_table.c` で「標準」済み。共通ヘルパー `baccus_settings_migrate_blur_theme(s, already_migrated)` を追加（移行済みフラグは各プラットフォームの保存層が持つ）。Phosh/PocketMarketOS等coreを使う対象はこのヘルパー＋自前のフラグ保存で同等にすること。

### アドレス欄タップでフォーカスが付かない問題（iOS）
- 競合要因: アドレス欄上の `addressPan`（cancelsTouchesInView=YES）がタップのタッチをキャンセルし得たこと、タブスワイプOFF時もパンが開始してタッチを奪ったまま終了時に何もしない経路があったこと、画面端パン（特に下端、バーが下部にあるためアドレス欄下部が端判定域）がバー上のタッチを奪い得たこと、サイドバー表示中はdimがバーの前面にありアドレス欄タップがdimに吸われたこと。
- 修正: アドレス欄に専用タップ認識 `addressTap`（cancelsTouchesInView=NO、delaysTouchesBegan/Ended=NO、他認識と同時認識可）を追加し、未フォーカス時のみ `focusAddress` する（編集中のカーソル移動タップは邪魔しない）。タブスワイプOFF・編集中は `addressPan` を開始させない。`addressPan` 終了時の小さい移動はスワイプ設定に関わらずフォーカスする。画面端パンはバー/検索バー上のタッチを受け取らない。前面順は dim→バー→サイドバー（サイドバー表示中もアドレス欄をタップできる）。`focusAddress` はスクロール非表示状態を解除してからフォーカスする。
- 他プラットフォーム: アドレス欄のスワイプ認識がタップをキャンセルしないこと、端ジェスチャがツールバー上のタッチを奪わないこと、サイドバー表示中もアドレス欄がタップできることを同等に満たすこと。

### ページJS注入の読込済みガード（iOS）
- 従来iOSは再注入のたびに `baccus-features.js`（約50KB）全体を再評価し、misc区間のリスナー/ボタンが重複し得た（Android/desktopの `features-runtime.js` には `__baccusRuntime.apply()` ガードが既にあった）。
- `baccus-features.js`: 読込済みなら冒頭で `window.__baccusFeaturesRefresh()` だけ実行して戻る。CSS生成区間を `applyCss()` にまとめ（misc区間に散っていた純CSSのadd、blurTheme/anim05/tts08/devx11/cam15/disp08/gestureConflictGuard/indev04/print11含む）、refreshは `applyCss()+applyAll()` でconfig最新値に追従する（ネオン→標準でCSSが消え、選び直せば戻る）。add()はapplyCss中バッチ化しstyle書き換えは1回だけ。読込完了時に `window.__baccusFeaturesLoaded=true`。
- Shell.m: `BCInjectFeatures(session)` がまず小さいprobe（config更新＋refresh、戻り値true/false）を送り、読込済みなら本体を送らない。未読込/失敗時のみ従来通り本体を注入する。呼び出し3か所（読み込み完了・カスタム機能変更・画像軽量化トグル）を置換。
- 他プラットフォーム: Android/desktopは既存ガード維持。coreの `baccus_build_page_injection` を使う対象も読込済みガード＋refresh相当を入れること。

## 2026-12-19 Tor状態ポーリング延長
- Tor bootstrap状態確認は2秒間隔×300回（最大600秒）。simulatorでONから100%まで約162秒かかり、従来の120秒打ち切りでは接続済みに更新されなかったため延長。全プラットフォーム同等。

## 2026-12-19 UI不具合修正（iOS基準、全プラットフォーム適用）
- リンク/画像長押しメニュー: 判定を単一タッチ追跡に変更。閾値は設定値にかかわらず600〜1000ms、touchend/touchcancel/10px超移動/スクロール/2本指/click/pagehide/非表示で取消し、タイマー上書き漏れを防止。発火時は押下継続・スクロール不変・要素接続を再確認し、押下時間をネイティブ側でも600ms未満は棄却。発火直後のclickは抑止して遷移しない。リンクはlongPressMenu、画像はlongPressMenuまたはimg01有効時のみ。
- Google検索ボックス: 既定注入CSS・最小フォント12px・モバイルviewportは無関係と切り分け、Geckoのflex最小コンテンツ幅でレンズ側が折り返す対策として、google.*の検索フォームだけflex-wrap:nowrap、検索欄min-width:0/flex:1、svg flex:noneを注入。
- ツールバーURL表示: domainHighlight既定ONによるSemiboldを廃止し常時Regular（Web表示と同じ太さ）。
- 画面分割/PiP固まり: 真因はlayoutSplitが毎回[host setNeedsLayout]し、viewDidLayoutSubviews→refresh→layoutOverlay→layoutSplitで無限レイアウトループになっていたこと。setNeedsLayout削除、frameは差分時のみ設定、前面化は必要な時だけ。分割/PiPの初期読み込みは次runloopへ遅延し、明示読み込みを上書きしない。非表示タブ相当セッション（分割/PiP）の開始/進捗ではツールバー再描画しない。
- Welcome二重: 既にWelcomeがpresent済みなら再presentしない。present/ dismiss遷移中は出さない。「始める！」は一度だけ処理し、HTML表示完了後のfallback（ネイティブ始める！）は出さず、fallback時はWebセッションを閉じて重ねない。

## 2026-12-19 Tor実機クラッシュ対策・JIT切替・重いページ対策（iOS基準）
- Tor: tor_run_mainをGCD（512KBスタック）から専用NSThread（8MBスタック、QoS utility、名前BaccusTor）へ移した。軽量設定を追加（DisableAllSwap 0、DisableDebuggerAttachment 0、HardwareAccel 0、MaxMemInQueues 16MB、ConstrainedSockets 1/ConstrainedSockSize 8192、NumEntryGuards 1、FetchDirInfoEarly/FetchUselessDescriptors/DownloadExtraInfo/DirCache 0、ClientUseIPv6/ClientPreferIPv6ORPort 0、NewCircuitPeriod 60、MaxCircuitDirtiness 600、CircuitBuildTimeout 60、SocksTimeout 45、KeepalivePeriod 60、OR/ExtOR/DNS/Trans/HTTPTunnelポート0、BridgeRelay/ExitRelay/PublishServerDescriptor 0）。DataDirectoryは0700。SHA512非対応CPU（A10等）ではOPENSSL_armcapを0x3d（CRC32対応時は0x7d）に固定し、SHA512/SHA3/EOR3/RNDR等の非対応命令経路を遮断。起動マーカー解除は120秒生存またはbootstrap100%（従来20秒）。Tor開始・bootstrap進捗変化・終了をメモリ数値付きでログ。
- JIT: javascript.options.main_process_disable_jitとother_processes_disable_jitをbaccus.jit.offと同値でuser.jsへ書く（iOS既定trueが単一プロセスで常時sm-nojit化していた真因）。JITオフON=disable_jit true＋MOZ_JS_NOJIT_TIER=1でsm-nojit、OFF=全てfalse＋環境変数解除で通常JIT（実行可能メモリprobe失敗時はコア側でsm-nojitへ自動フォールバック）。反映は再起動後。起動時に実行可能メモリprobe（MAP_JIT→mprotect）と適用状態を記録し、設定に「JIT状態」行（実行中モード＋再起動後予定）を追加。子プロセス用ptrace JITはJITオフ時は実行しない。
- 重いJS/Wasmページ（browserbench等）: 物理メモリ2GB以下でJSヒープ上限160MB、GC閾値引き下げ（allocation 8MB、malloc 12MB、urgent 8MB、成長率110/150/115%、helper thread 1）、Ion閾値20000、Wasm huge memory無効・コードキャッシュ無効・最適化JIT無効、画像デコード24MB/画像キャッシュ4MB、メディアメモリキャッシュ4MB、bfcache viewer 0、低メモリ時タブアンロード（非アクティブ60秒）を明示。メモリ警告時は裏タブ解放（既存）に加えタブ数とメモリ数値をログ。

## 2026-12-19 設定再構成・初期量・エラーゲーム（iOS基準）
- 設定順: 基本→見た目→ホームページ→プライバシー→拡張機能→同期・入力→性能→PDF→DNS→スクリプト→カスタム→エンジン→About。初期は基本のみ展開。見た目はMy/Myボタン画像/サイズ/削除/固定ボタン/サイドバー項目を先頭に。同期・入力は検索/使い方を先頭に。内容物は不変。
- My初期値は6件（再読込・ページ内検索・共有・ブックマーク・デスクトップ表示・設定）。保存済みMyは保持、追加はMy編集から。
- カスタム機能は初期8グループ折りたたみ（グループ→ジャンル→機能、検索は横断即表示）。
- ページ読み込みエラー時はモノクロドットの3リールスロット（回す/止める×3、3揃い・チェリーで当たり演出、GOGOランプ点滅）＋再読み込み/閉じる付きエラー画面。

## 2026-12-19 翻訳トグル・カーソル・言語設定（iOS基準、全プラットフォーム適用）
- 翻訳はオン/オフ別ボタンにせず1つのトグルに統一（Myカタログの「原文に戻す」別項目は削除、翻訳バー/AI翻訳ボタンは翻訳中「原文に戻す」表示で同じボタンが切替、Myの翻訳も同じトグル動作）。
- 翻訳が効かなかった原因は廃止された `translate.google.com/translate?sl=auto&tl=..&u=..` へ新規タブで飛ばしていたこと（uのエンコードもURLQueryAllowedで&等が素通り）。現行の `*.translate.goog` プロキシ形式（ホストの-を--、.を-に変換し `_x_tr_sl=auto&_x_tr_tl=対象&_x_tr_hl=対象` 付与）で同じタブを翻訳表示に切り替え、もう一度押すと保存した原文URL（無ければホスト逆変換＋_x_tr_*除去）へ戻す。選択テキスト翻訳も対象言語追従＋厳密なパーセントエンコードに修正。
- ツールバーの文字入力カーソル: 設定「見た目」→「カーソル」で色相/鮮やかさ/明るさスライダー、カラーコード（#rrggbb）指定、太さ1〜8、プレビュー、標準に戻す。アドレス欄はtintColor＋caretRect幅で即反映（baccus.cursor.color / baccus.cursor.width）。
- 言語設定: 設定「基本」→「言語」で表示言語とWeb言語を主要約80言語（検索可・現地名表示）から選択。表示言語はAppleLanguages＋設定画面タイトル/セクション名（主要8言語）に反映し全体は再起動後。Web言語はintl.accept_languages（選択言語→基底→ja→en-US→en）、intl.locale.requested、general.useragent.locale、翻訳先言語に反映。Web言語未設定時は表示言語、それも未設定時は従来のlang19（日本語優先/英語優先）。

## 2026-12-19 エラー画面スロット本格化
- 全エラー（HTTP/DNS/TLS/接続拒否/タイムアウト/ファイル不在/権限/エンジン初期化失敗/タブクラッシュ/拡張機能/ダウンロード/アップデート等）をモノクロドット＋英語のスロット画面で表示。Failed open pages! Why? をタップでエラーコード数字→英語メッセージ→コピーしてWhy?に戻る。ランプ表記はLet's Go!!。リール21コマ個別配列、内部抽選・フラグ持ち越し・最大4コマ引き込み停止制御、払い出し、CREDIT/PAY/WIN。図柄・表記はオリジナル。

## 2026-12-19 拡張ストア・AdGuard・長押し（iOS基準、全プラットフォーム適用）
- ストアボタン書き換え: ページ注入はjavascript: URL＋eval経由のため、AMO/Chrome Web StoreのCSP（script-srcにunsafe-inline/unsafe-evalなし）で注入自体が実行されなかった。iOSは内蔵拡張baccus-store@kyrokage-ame（manifest＋bridge.js＋store-content.jsを起動前にprofile/extensionsへ生成、内容変化時のみ差し替え、一覧には出さない）のcontent scriptでストア5ホストへ注入する。bridgeはpromptマーカー経由でbaccusStoreメッセージをネイティブへ渡す。AMOでcontent scriptを動かすためextensions.webextensions.restrictedDomainsを空にし、extensions.quarantinedDomains.enabledをfalseにする。注入到達はhtml要素のdata-baccus-store-injected属性で確認できる。store-content.jsはReact等の再描画でボタン文言が戻ってもcharacterData監視＋1秒間隔（最大120回）の再主張で「Baccusに追加」に戻す。
- インストール完了: GeckoView:WebExtension:InstallPrompt/UpdatePrompt/OptionalPromptとOn*はruntimeだけでなくsession側ディスパッチャでも応答する（無応答だとAMOのInstallingで止まる）。On*で拡張一覧キャッシュを破棄してサイドバーを再構築し、extension.urlからUUIDを記録して次回起動のuuids prefに含める。ファイルインストールは配置先extensions/<id>.xpi自身ではなく元ファイル（同一なら一時コピー）をGeckoへ渡し、Install成功後のEnable失敗では失敗扱いにしない。待機はInstall 90秒・ネイティブ側100秒。
- 長押し: 閾値は設定indev13を350〜1000msで尊重（既定500ms。従来は600ms下限＋ネイティブ600ms未満棄却の二重ガードで、Geckoの約500ms長押しcontextmenu/touchcancelに負けて発火しなかった）。contextmenuでもシートを出し、タイマー早期発火時は残り時間で再予約する。移動取消しは18px、スクロール取消しは8px、ネイティブ棄却は350ms未満のみ、発火後1200ms以内のclickは抑止。通常タップでは出ない。

## 2026-12-19 ホームページ保管方式・広告配置（iOS基準、全プラットフォーム適用）
- home://pageはネットへ直接参照せず、GitHub Pages（https://kyrokage-ame.github.io/Baccus/ 、Baccusリポジトリadsブランチdocs/index.html）から取得したHTMLをアプリ内（Application Support/BaccusHome/home.html）に保管し、保管したものを表示する。保管ファイルは0444読み取り専用、SHA-256を保存し、表示前に照合して改変・破損時は保管を捨てて取り直す（編集UIなし）。
- 更新はその日最初にアプリを開いたとき（起動・前面化・ホーム表示時）に裏で取得して保管し直す。表示は保管済みを即出し、更新分は次回ホーム表示から使う。取得失敗・検証失敗（200以外、500B未満、2MB超、baccus://searchやhtmlを含まない）時は保管済みを維持する。保管が無い初回のみ同梱の最小ホーム（Resources/home/home.html、ロゴ＋丸い検索バー＋ウィジェット）を出す。Pagesが消えても保管済み/同梱ホームで表示できる。Tor有効時はTor経由（SOCKS5 9050）で取得する。
- 見た目はBing式: 上にロゴ、その下に丸い検索バー。ロゴはHTML側プレースホルダ（img#baccus-logo、src=baccus://logo）をアプリが同梱home/logo.pngのfile URLへ差し替える（画像バイナリをPagesへ置かないため）。
- 検索はHTMLからbaccus://search?q=...でアプリへ渡し、アプリが設定の検索エンジン（19種＋カスタムURL %s）で開く。URLらしく見える入力は通常のアドレス入力と同じ判定で開く。HTMLに検索エンジンを固定しない。
- 広告配置: 検索バー下にNative Bannerをカード型枠、その下にウィジェット類、スクロール先にBanner 300x250、画面下部（ツールバーすぐ上想定）にBanner 320x50固定。検索バー上・検索入力中には広告を出さない。
- 広告隔離: 広告スクリプトは第三者コードのため、ホームHTML本体と分けてsandbox iframe内だけで動かし、広告側から親ページ・検索・設定・ブリッジに触れない形にする。home://pageの特権経路（ウィジェット注入等）に広告JSを直接混ぜない。
- ウィジェット互換: アプリは従来通りwindow.__baccusHomeWidgets / __baccusHomeDataを注入しbaccus-home-widgetsイベントを発火する。保管HTML側はそれを受けてウィジェット領域に描画する。
- 広告ラベル・サイズ: 各広告枠（Native/300x250/320x50）の左上に小さい灰色背景で「広告」と表示し、薄い背景と境界線で区別する。320x50は固定サイズのまま、300x250は8割（240x200表示、transform scale .8）に縮小して下の方に置く。Nativeは枠幅に合わせて調整する。各枠にはdata-baccus-ad属性を付ける。
- 広告解除鍵: 設定About「広告を消す」に名前入力欄・シークレット入力欄・OKボタン・有効状態表示・解除ボタンを置く。OKを押したそのときにGitHub Pages（adsブランチdocs/keys.json、https://kyrokage-ame.github.io/Baccus/keys.json）を取得して照合する。合えば有効化、合わなければその場で表示、取得失敗時はその旨表示して有効化しない。有効化後は名前をUserDefaults、シークレットをKeychain（service app.kyrokage-ame.baccus.adkey、account=名前、WhenUnlockedThisDeviceOnly）に保存し、その日最初の起動の日次更新時に再照合する。リストから消えていたら広告を戻し、取得失敗時は前回状態を維持する。普段のホーム表示ではリスト取得でネットに行かない（OK時と日次更新時のみ）。表示時は保管HTML自体を変更せず、表示用コピーから広告枠（ad-card/ad-300/ad-bottom）だけを取り除いて表示する。
- 鍵リスト形式: {"keys":[{"name":"名前","salt":"ランダムな16進ソルト","hash":"SHA-256(salt + ':' + name + ':' + secret) の16進小文字"}]}。シークレット平文はリスト・リポジトリ・Pagesのどこにも置かない。広告なし用HTMLを公開URLに置く形にもしない。
- 発行手順: ユーザーが「広告解除鍵を発行して」と言ったら、名前を決め、十分に長いランダムなシークレットとソルトを自動生成し、上記形式でhashだけをkeys.jsonへ追加してadsブランチへpushし、名前とシークレットをユーザーへ一度だけ渡す。無効化はkeys.jsonから該当エントリを削除してpushする（各端末は次回日次再照合で広告が戻る）。初期状態は空リスト {"keys":[]}。
- 広告クリック後の非表示: ホームHTML側でwindow blur時にdocument.activeElementが広告枠（data-baccus-ad）内のiframeならクリックとみなし、全広告枠をその場で取り除いてBaccusBridge（kind=adClick）でアプリへ通知する。アプリは期限（現在時刻+5分）をUserDefaults baccus.adfree.hideUntilへ保存し、期限内はアプリ再起動・ホーム再表示でも表示用コピーから広告枠を取り除く（保管HTML自体は不変、広告解除鍵有効時と同じ経路）。期限後は広告が戻る。誘導文言は入れない。誤検知: 広告枠をタップして焦点が移るだけでも検知する（クリック完了は区別できない）。
- ホームHTML最終形（2026-12-19、adsブランチcommit 71c6b91f69ed55cc3665d98bf124c96532e27474）: ロゴは透過PNG（platform/ios/Resources/home/logo.pngを184pxに縮小しbase64埋め込み、白背景logo.svg不使用、外部取得なしでオフラインでも表示）。広告はNative Banner1枠だけ（300x250と320x50は削除、クリックしても開かない/読み込まれないため）。その1枠も158x118pxの小さいタイル型で「広告」ラベル付き。クリック検知時は即削除せず1.2秒後に非表示にして広告先ページが開くのを邪魔しない（×ボタンなし、クリックで5分消える仕組みが代わり）。コンテンツはショートカット6件・最近の検索（cookie/localStorage）・ニュースRSS+cache・今日の日付/天気/乗換・よく見るサイト/ニュース/天気交通/買い物/調べもの/エンタメのリンクタイル群で、広告をタイルの中に紛れさせる。上の広告配置・サイズ・ロゴ差し替えの記述はこの最終形で上書きされる。
- ホームHTMLコンテンツタイルはcommit 82ba3fb3f032be6d115844d1125abbb68ff385fcで入れ直し、Pages反映（タイル8件・広告1枠）確認済み（上のcommit表記の訂正）。
- ホームHTML最新形（2026-12-19、adsブランチcommit fce60cc4f2bba6e0356e92629f256c22dea8449d、Pages反映確認済み）: ロゴはGitHubのlogo.svgそのまま（raw URL、mix-blend-mode:multiplyで白背景を馴染ませる。透過PNG埋め込みは廃止、グラデーションがおかしいため。オフライン時はロゴだけ出ない可能性あり、アプリ側注入で同梱logo.pngへ差し替える）。広告1枠はニュース枠の中に組み込み、広告の下はニュースリンクで埋めて枠も一体にする。上の透過PNG埋め込みの記述はこの形で上書きされる。
- ホームHTML確定形（2026-12-19、adsブランチcommit 5b8870410395eddb0832452f7c161fa3e9da36e2、ユーザー承認済み）: アイコン一行・高画質ファビコンを含む現行形で確定。

## 2026-12-19 21:14実機不具合修正（iOS先行、全プラットフォームへ同適用）
- ホームアドレス乗っ取り: 広告srcdoc iframeのサブフレームLocationChange（about:srcdoc）が単一プロセス構成でトップレベル扱いになりtab.urlStringを上書きしていた。BCGeckoBackendでabout:srcdoc/about:secdocを無視し、Shellのホーム離脱判定はホーム表示中はhttp/httpsのみにした。
- 広告不読: srcdoc＋file親＋不透明オリジンでは広告スクリプトのドメイン判定で空応答になるため、adsブランチdocs/ad.html（Native Bannerのみ、commit 72a68904c5603f1ce5049ae81406de41e7d2fa6f）を実URL iframe（sandbox維持）で読む形に変更。ホームHTMLは日次更新で差し替わる。
- AMO: Android Firefox UAをやめデスクトップFirefox UA（Windows NT 10.0; rv:162.0）に変更。「Android版Firefox拡張機能」表示を解消。
- Chromeウェブストア再読み込みループ: URL変更のたびにUA不一致でreload＋ストアJS再注入していたため、同一URLでは1回だけreloadし、URL変更時のJS再注入をやめた（読み込み完了時の注入は維持）。
- 拡張追加ローディング: Tor未接続でもTor用セッションで取得して止まっていたため、取得系はTor「接続済み」のときだけTorセッションを使う。
- Tor起動しない: 起動中フラグが残るとTor自体を無効化するクラッシュループ防止ガードが有効化を消していたため、フラグだけ消して通常起動する形に変更。
- JITオンでクラッシュ: 単一プロセスでは子プロセス用ptrace JIT有効化が働かず、メインに当たっていなかった。起動時にts_ptrace_jitを自プロセスへ当て、失敗時はsm-nojitへ自動フォールバックして落ちない形にした（baccus.jit.ptrace既定ON化）。
- ファビコン: ページ宣言link[rel~=icon]→/favicon.ico→/apple-touch-icon.png→Google s2（sz=128）→httpの順で実読み込み。ICO内蔵PNGも復号。タブ一覧・サイドバー両方、home://pageは背景白アプリアイコン維持。Tor接続中はTor経由取得。
- アプリアイコン変更アラート: CFBundleIconNameをprimary/全alternateに明示し、Whiteもalternateとして登録してnil指定をやめた。
- 内蔵ストア拡張baccus-store@kyrokage-ame生成処理を再実装（manifest＋bridge.js＋store-content.js、内容変化時のみ差し替え）。

## 2026-12-19 22:11実機不具合修正（iOS先行）
- Torクラッシュ真因: OPENSSL_armcapの0x7dはbit6=SHA512を含み、SHA512非対応A10で未定義命令SIGILL。0x3d固定に修正（CRC32ビットではない）。
- JIT: ptrace後にCS_DEBUGGED確認＋リトライ、トグルON時はsm-nojitへフォールバックしない、wasm JITは当面OFF、トグル即時pref適用をやめ再起動後反映に統一。コア側（実行可能メモリ予約256MB→64MB、実行probe、pthread_jit_write_protect_np）はユーザー許可待ち。
- ホーム検索入力不可: outsideTapがWeb入力中もendEditingしていたため、ネイティブ欄限定に修正。ホームHTMLはinput type=text/inputmode=search、caret-color明示、typing時の広告非表示はopacity方式、ロゴは相対logo.png（アプリがBaccusHomeへ同梱ロゴをコピー）。
- 広告空表示: sandboxにallow-same-origin追加＋referrerpolicy、iframe実寸158x118でtransform縮小廃止。ホーム本体は取得→保管→file表示のまま、広告フレームのみ登録ドメインhttpsサブリソース（保管相対参照はドメイン不一致でno-fillのため）。
- 拡張アイコン: manifest icons/action default_iconをxpiから読んで一覧表示。内蔵baccus-storeは一覧から除外。拡張ページは読み込み中/失敗表示とURLログを追加。
- ストアモバイル表示: ストア特例デスクトップUAを廃止し、AMOはFirefox Android UA、Chrome/Operaは通常モバイルUA。store-content.jsのデスクトップ偽装を削除（両コピー）。
- ツールバー近くの浮遊「Baccusに追加」ボタンを削除（ページ内書き換えボタンに一本化）。
- サイトを開くたびクラッシュ判定: GeckoView:DOMWindowCloseをクラッシュ扱いしていたため削除。
- エラー画面再設計: フルスクリーン占有をやめ、白背景・黒基調で画面より一回り小さいカード型（ツールバーが見えるOverFullScreen、スロットはカード内小表示、エラーコード/メッセージ/コピー/再読み込み/閉じる維持、外側タップで閉じる）。

## 2026-12-19 JIT全方式対応（iOS先行、コア再ビルド前）
- 判定順序（Shell.m BCResolveJit、Gecko初期化前）: simulator→dynamic-codesigning/allow-jit entitlement→起動時点でCS_DEBUGGED（AltJIT/StikDebug/SideStore/Jitterbug/idevicedebug/Xcode等のデバッガ接続、方式は区別不可）→ts_ptrace_jit自プロセス（TrollStore）→失敗時はsm-nojitへ落として設定「JIT状態」に有効化できなかった旨を表示。PT_TRACE_ME自己ptraceはiOS 14で塞がれたため使わない。
- 実行probe: MAP_JITはentitlement有/simulator時のみ試し、W^X mprotect（RW→書込→RX→実行→42確認、SIGBUS/SIGSEGVはsigsetjmpで捕捉）を全方式で実際に実行してから通常JITを有効にする。結果はbaccus.jit.method/execProbe/appliedOff/fallbackへ記録し、BACCUS_JIT_EXEC_MODE=map-jit|mprotectをコアへ渡す。JITオフ時は従来通りMOZ_JS_NOJIT_TIER=1＋disable_jit。
- 子プロセス: entitlement/simulator方式は子も自力JIT可として報告、trollstore-ptrace方式のみts_ptrace_jitを子へ当てる。デバッガ接続方式はメインのみ有効で子はJIT不可を正直に報告（単一プロセス前提）。
- Info.plist: ALTDeviceID（空、AltStoreがUDIDへ置換）とNSBonjourServicesへ_altserver._tcpを追加。AltKit本体は未組み込みで、AltStore長押しEnable JIT等の外部接続で有効化する形。
- コア改訂案（パッチ0018/0022改訂済み、エンジンビルド未開始）: MaxCodeBytesPerProcess 256MB→64MB、reserveは方式別（map-jit=MAP_JIT RWX、mprotect=PROT_NONE予約→commit/reprotect/decommitでmprotect W^X切替、MAP_JITなしRWXフォールバック廃止）、writeProtectCodeはmprotect方式のみtrue、AutoMarkJitCodeWritableForThreadはiOSではno-op維持（pthread_jit_write_protect_npはiOSに無いため、書込はAutoWritableJitCode/ReprotectRegion経由が前提）、0022のprobeは書込→実行→42確認まで行い失敗時はdisableJitBackend→sm-nojit（portable baseline）。
- 未確認: 実機（TrollStore iPhone 7）・AltStore/SideStore/StikDebug実接続・simulator目視・パッチ適用とコア再ビルド後の通常JIT実効。A12+ iOS 15以降はdynamic-codesigning/com.apple.private.cs.debuggerが禁止entitlementで署名時点で起動クラッシュするため、現行entitlementsのままではTrollStore A12+では起動しない（AltStore等は再署名で剥がれる）。

## 2026-12-19 DRM完全実装・JIT全方式（iOS先行、全プラットフォーム適用）
- DRMコア（core/drm/）にGMP CDMシム（core/drm/gmp_shim/、CDM interface version 10、InitializeCdmModule_4/CreateCdmInstance/DeinitializeCdmModule/GetCdmVersionの4エクスポート、decrypt-only）を実装し、iOSビルドでgmp-baccus-drm/1.0/libbaccus-drm.dylibとして同梱（manifest、rpath、strip、ldid署名、chmodはlibclearkeyと同等）。profile/user.jsにmedia.eme.enabled=true、media.eme.require-app-approval=false。
- プロトコル入口（core/drm/baccus_protocol.*）: Widevine/PlayReady/FairPlayのPSSH・init data形式解析、ライセンス要求・応答の封筒形式、robustness/セッション種別の能力交渉をC99で実装。正規CDM証明の偽装・鍵の不正取得はしない。bridge-onlyキーシステムはCDM生成時に拒否を維持。
- テスト実測: コア単体90/90・クロス13/13、プロトコル161/161・クロス13/13、GMPシム46/46（ClearKey/Baccus DRMセッション往復とcenc/cbcs復号、モックホスト）。
- リポジトリ直下にBaccus-DRM/フォルダ（sm-nojit方式: README日英、LICENSE MPL-2.0、src/にコア＋プロトコル＋gmp_shim、scripts/に単体・プロトコル・シムテスト）を作成し、単体でビルド・テストできる形にした。
- 合法ルート確定: iOS自前Gecko内でNetflix等の実サービスの鍵取得まで合法に通るルートは無い（サービスは認めたCDM証明にしか鍵を出さない、iOSの認められたCDMはFairPlayのみで入口はWebKit/AVFoundation、NetflixはiPhoneブラウザ再生を対応外）。合法ルートはOS提供CDMへの受け渡しのみ: iOS=WKWebView/SFSafariViewController（FairPlay）、Android=MediaDrm/Widevine、Windows=Media Foundation/PlayReady、Linux=Widevine GMP。ClearKey/Baccus DRM/ChinaDRM形式は全OSでコア内復号。
- JIT全方式対応: TrollStore専用でなく、ptrace系・AltStore/SideStore系・StikDebug等のデバッガ接続系を含め、実行時に使える方式を検出して自動選択する形をアプリ側に実装。JITオン時は通常JITが実際に有効な状態で落ちないこと、sm-nojitフォールバックで有効化したことにしない（JITオフ時のsm-nojitは従来通り）。コア側はパッチ0018/0022改訂（実行可能メモリ予約64MB化＋errnoログ、実行probe、write-protect切替）を確定し、エンジン再ビルドはユーザー確認後に開始する。
- iOS DRM再生タブ（2026-12-19）: 保護付き動画サービス（Netflix、Prime Video、Disney+、TVer、Hulu、U-NEXT、ABEMA、Spotify、DAZN、WOWOW、Lemino、FOD、Paravi、Max、Paramount+、Peacock、Amazon動画パス）を検出すると、タブをWKWebViewベースのDRM再生タブで開く。タブ一覧・ツールバー・アドレス表示・戻る/進む/再読み込み/閉じるはBaccus UIのまま。FairPlay証明書・ライセンス往復はWebKitとサービスJSが処理し鍵に触らない。設定「DRM再生タブ」（baccus.drm.webtab、既定ON）で無効化可。Tor ON時は自動切り替えしない（Tor経由にならないため）。PC表示ON時はデスクトップSafari名乗り、通常はWKWebView既定（iPhone Safari相当）名乗り。プライベートタブは非永続データストア。WKWebViewとGeckoでCookie/ストレージ分離。meow.tomlにWebKitフレームワーク追加。他プラットフォームはOS提供CDM（Android=MediaDrm/Widevine、Windows=PlayReady、Linux=Widevine GMP）が正規経路でDRM再生タブ相当は不要。Android現物はGeckoView EME経由Widevine入りを確認済み（再確認は記録のみ）。
- Baccus独自キーシステム完成（2026-12-19）: app.kyrokageame.baccus.drm向け参照ライセンスサーバーをBaccus-DRM/server/に追加（Python標準ライブラリのみ、BDR1要求→wrapped license発行、鍵登録・ポリシー・失効・デバイス束縛・トークン認証、config.example.json、パッケージング手順server/README.md、EMEプレイヤー例examples/player.html）。GMPセッション更新は連結した複数wrapped license（156バイト×n）を受け付けるよう拡張（core/drmとBaccus-DRM/src両方）。scripts/server_test.pyでサーバー発行ライセンスをCコアで検証しコンテンツ鍵一致を確認。既存商用サービスは独自キーシステムを受け付けない（認めたCDMにしか鍵を出さない）ため、既存サービス再生はOS CDM受け渡しが担う。
- DRM網羅調査（2026-12-19）: Mozilla過去ソース（Primetime導入〜廃止、Widevine GMP配布/AUS/ハッシュ/コンテンツ署名、VMP、PlayReady MFCDM、ClearKey、EME-free）、iOS先行事例（Firefox iOS=WebKit FairPlay、Mozilla Geckoプロトタイプ未出荷、ReynardはDRM記載なし）、他OS経路（Android MediaDrm、Windows PlayReady、Linux Widevine GMP、macOS FairPlay）を一次ソースで調査しBaccus-DRM/HISTORY.mdに出典付きで記録。合法に使える過去仕組みはEME/GMP配管設計・ClearKey・OS CDM橋渡しの型のみで、Primetime復活・Widevine配布経路流用・VMP流用・PlayReady移植は不可と確定。組み込み済み経路（WKWebView DRM再生タブ、Baccus独自キーシステム＋ライセンスサーバー）以外に新たに組み込める合法経路は無かった。

## DRM残存合法ルート精査（2026-12-19 23:18指示分）

Netflix公式パートナー経路、iPad Safari条件・名乗り合法性、AVPlayer FairPlay、Widevine/PlayReady/FPS正規ライセンス、マイナーキーシステム、ブラウザベンダー前例を精査済み。新たに実装で通せる合法ルートは無し。Widevine iOS CDMは2024-01-01 EOL。iOSで合法なのはWKWebView FairPlay受け渡しとサービス提供HLSへのAVPlayer委譲のみ。デスクトップ版ではcastLabs 3PLが残る。詳細はBaccus-DRM/HISTORY.md。

## DRM最終精査（2026-12-19 23:23指示分）

- AirPlayはWKWebView DRM再生タブでallowsAirPlayForMediaPlayback有効化済み。ただしNetflixは2019年にiOS AirPlay対応を終了しており送れない。許可サービスのみ条件付き。
- Netflix公式アプリ連携を実装: 外部アプリで開くメニューでnetflix.comの/title/・/watch/のときだけ「Netflixアプリで開く」を出し、universalLinksOnlyで開く。失敗時は飛ばさずアラートのみ。現行NetflixアプリはiOS 26.0以降要求でiPhone 7実機成立は保証できない。
- Kodi/WASM/Shaka offline/persistent session/拡張機能経由/欧州DMA・日本スマホ新法/Meta Quest前例/TV SDK・PWA・ゲーム機等の未調査角度を精査し、iPhone 7のBaccus内でNetflix等の鍵が新たに出る合法経路は無いと確定。詳細はBaccus-DRM/HISTORY.md。

## DRM過去ブラウザ網羅調査（2026-12-19 23:27指示分）

iOS/モバイル・組み込み・TV・ゲーム機・車載/デスクトップ/クラウドレンダリング型の過去・現行ブラウザを網羅調査済み。Netflix等の商用DRM再生が通ったものはOS提供型・会社ライセンス＋VMP署名型・OEM機器認証型のどれかで証明を得ており、証明なし型とサーバー描画型は通っていない。新たに組み込める合法経路は無くコード変更なし。詳細はBaccus-DRM/HISTORY.md。
