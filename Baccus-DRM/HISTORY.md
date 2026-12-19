# Baccus DRM 調査: Mozilla過去ソース・iOS先行事例・他OS経路（2026-12-19）

合法のみ。CDM証明偽造、他者CDM・鍵流用、DRM回避は対象外。

## 結論

過去のMozilla仕組みで合法に使えるのは、EME APIとGMP配管の設計、ClearKey、OS提供CDMへの橋渡しという型、自前キーシステム（Baccus DRM）とそのライセンスサーバーである。Adobe Primetimeは廃止済みで復活不可。Widevine CDMはGoogleとの配布・ライセンス前提で、Firefox向け配布経路（AUS/GMPProvider）や他OSバイナリをBaccusへ流用する権利は無い。VMP署名はブラウザ真正性の証明で流用・偽造不可。PlayReadyはWindows Media Foundationの保護経路でiOSへ移植できる部品ではない。FairPlayはWebKit/AVFoundation内部の保護経路で、Gecko MSEへ差し込める公開CDMは無い。iOSで既存サービス再生を合法に担えるのはWKWebView（WebKit FairPlay）への受け渡しと、HLSが公開される場合のAVPlayer委譲のみ。独自キーシステムはコンテンツ提供者がBaccus DRMで配信する形で完成させ、既存商用サービスは受け付けない。

## Mozilla歴史

- 2014 MozillaがEME/Adobe採用発表。閉じたCDMの周りにオープンソースのラッパー/サンドボックス。https://blog.mozilla.org/en/mozilla/drm-and-the-challenge-of-serving-users/
- Firefox 38（2015）EME正式導入、Adobe Primetime CDM（Windows Vista以降32bitのみ、com.adobe.primetime、旧com.adobe.access互換）。https://blog.mozilla.org/en/firefox/update-on-digital-rights-management-and-firefox/ https://bugzilla.mozilla.org/show_bug.cgi?id=1129229
- Firefox 47（2016）Widevine CDM導入（Windows/Mac）。https://www.firefox.com/en-US/firefox/47.0/releasenotes/
- Firefox 49 Linux Widevine。https://www.firefox.com/en-US/firefox/49.0/releasenotes/ https://bugzilla.mozilla.org/show_bug.cgi?id=1265235
- AndroidはGMPダウンロードでなくMediaDrmCDMProxyがAndroid内蔵Widevine APIを使う。https://blog.pearce.org.nz/2019/06/firefoxs-gecko-media-plugin-eme.html https://bugzilla.mozilla.org/show_bug.cgi?id=1306185
- Primetime終了: Firefox 52で既定ダウンロード停止・非表示（ダウンロードサーバ停止見込み）、53で支援コード削除。https://bugzilla.mozilla.org/show_bug.cgi?id=1304899 https://bugzilla.mozilla.org/show_bug.cgi?id=1329538 https://bugzilla-dev.allizom.org/show_bug.cgi?id=1329543
- GMP配布: GMPProviderがAUS update.xml（製品・バージョン・プラットフォーム紐付け、コンテンツ署名検証、旧cert pinningはFirefox 149で削除）からURL・サイズ・SHA-512ハッシュを受け、Google/Ciscoホストからダウンロードしハッシュ照合、プロファイル内gmp-widevinecdm/<version>/へ配置、addPluginDirで登録。CDM内manifest.jsonは能力申告（x-cdm-codecs等）でライセンス証明ではない。https://blog.pearce.org.nz/2019/06/firefoxs-gecko-media-plugin-eme.html https://bugzilla.mozilla.org/1869070 https://bugzilla.mozilla.org/show_bug.cgi?id=1886799 https://bugzilla.mozilla.org/show_bug.cgi?id=1319159
- VMP: Desktop Browser CDMはVMP必須、LinuxはVMP利用不可。Windows/macOSは公式署名ビルドでないとWidevineが動かない。https://widevine.com/news_backup/ https://bugzilla.mozilla.org/show_bug.cgi?id=2079284 https://castlabs.com/security/widevine-certification/
- PlayReady: Windows Media Foundation経由、Firefox 132で選択サイトへ段階展開、キーシステムはcom.microsoft.playready.recommendation / .3000 / .3000.clearlead、許可リスト方式。https://bugzilla.mozilla.org/2079559 https://bugzilla.mozilla.org/show_bug.cgi?id=1810817 https://bugzilla.mozilla.org/show_bug.cgi?id=1959827
- ClearKey: Firefox同梱オープンソース、EMEベースライン、org.w3.clearkey。https://blog.pearce.org.nz/2019/06/firefoxs-gecko-media-plugin-eme.html
- EME-freeビルド: CDMをダウンロードしない配布形態（distribution.ini repack、MOZ_EMEはFirefox 51で削除しprefs制御へ）。DRM有効化の仕組みではない。https://bugzilla.mozilla.org/show_bug.cgi?id=1300654
- Widevine L1拡張（Windows、gmp-widevinecdm-l1、MFCDMプロセスで読む）もOS保護経路と結び付く。https://bugzilla.mozilla.org/show_bug.cgi?id=1858546
- ローカルGecko 162実ソース確認: dom/media/eme/KeySystemNames.hにclearkey/widevine(.experiment含む)/playready recommendation系、dom/media/gmp/GMPParent.cpp UpdatePluginTypeはWidevineCdm/gmpopenh264/clearkey/fakeのみ認識（baccus-drmはUnknown、登録パッチが要る既知阻害）、EMEUtils.hにPrimetimeはunsupportedとして列挙のみ残存、GMPProvider.sys.mjsにwidevine/clearkey/openh264定義。

## iOS先行事例

- Firefox for iOSはWKWebView/WebKitで、DRMはWebKit FairPlay継承、Widevineは積んでいない。https://wiki.mozilla.org/Mobile/iOS https://blog.mozilla.org/en/mozilla/internet-policy/apple-ios-browser-engine-rules/ https://bugs.webkit.org/show_bug.cgi?format=multiple&id=284841
- Mozilla Gecko iOSプロトタイプは未出荷（Bug 1882872 NEW）、DRM方式非公開。EU代替エンジン（iOS 17.4以降）・日本（iOS 26.2以降）制度はあるが非WebKitブラウザ出荷例なし、iOS 15.8.2は対象外。https://bugzilla.mozilla.org/show_bug.cgi?id=1882872 https://developer.apple.com/support/alternative-browser-engines
- ReynardはiOS Gecko先行事例だがREADME/FAQにWidevine/FairPlay/PlayReady/EME/DRM再生の記載なし。商用DRMを合法再生した先行事例として確認できない。https://github.com/minh-ton/reynard-browser https://github.com/minh-ton/reynard-browser/issues/130
- Chromium/Edge Blink iOSプロトタイプも未出荷、DRM方式非公開。
- FairPlay: AVPlayer+AVContentKeySession委譲は公開APIで可能（HLS公開時）。Gecko MSEへ暗号化サンプルを流して公開APIでFairPlay復号する経路は確認できない。私的エンタイトルメント流用は合法条件外。https://developer.apple.com/streaming/fps/
- Widevine iOS SDKはGoogle公式がiOS対応を掲げるがライセンシー向けで、公開ダウンロード可能なブラウザCDMは無い。正式契約+VMP+サービス許可が条件。https://developers.google.com/widevine/drm/overview
- PlayReady iOS SDKはパートナー経由で理論上可能だが費用・サービス承認未確認、優先度低。https://learn.microsoft.com/en-us/playready/overview/developing-applications

## 他OS経路と到達点

- Android: MediaDrm/MediaCrypto、端末L1/L3依存。アプリはL1でHD〜4K、ブラウザはサービス側上限（Firefox Android再有効化時Netflix/Prime 720p報道）。https://developer.android.com/reference/android/media/MediaDrm.html
- Windows: Widevine L3はNetflix概ね1080p上限、PlayReady SL3000は条件（GPU/HDCP2.2/HEVC/プラン/許可リスト）で4K可能性。https://learn.microsoft.com/en-us/windows/win32/api/mfcontentdecryptionmodule/nn-mfcontentdecryptionmodule-imfcontentdecryptionmodule
- Linux: Widevine GMPダウンロード、L3、VMPなし（サービスが未検証プラットフォームを許容する場合のみ通る）、720p〜1080p級。32bit Linuxは2021-05-31終了。
- macOS: Safari FairPlayは条件で2160p、Chrome/Firefox Widevine L3は概ね1080p。https://developer.apple.com/streaming/fps/
- 転用可: EME DOM、CDMProxy抽象、origin allowlist段階展開、robustness正直申告、GMP分離・ハッシュ検証・失効管理の設計、AVPlayer FairPlay委譲、WKWebView受け渡し。
- 転用不可: L1/SL3000証明・keybox・TEE、他OS CDMバイナリ、VMP信頼、Safari内部FairPlay CDM、robustness水増し申告。

## Baccusへの組み込み

- 実装済み: iOS DRM再生タブ（WKWebView、タブ/ツールバー統合）、Baccus独自キーシステム＋参照ライセンスサーバー＋プレイヤー例＋パッケージング手順、複数wrapped license受付。
- コア再ビルド時に入れる確定事項: JITパッチ0018/0022改訂、DRM登録パッチ（GMPParent plugin type追加、KeySystemConfigへapp.kyrokageame.baccus.drm/ChinaDRM追加、MOZ_GMP_PATH設定）。再ビルドは未開始、ユーザー確認後。

## 残存合法ルート精査（2026-12-19 23:18指示分）

- Netflix公式経路: NRDP/デバイス認証の対象はsmart TV・STB・streaming-stick makers、chipset vendors、pay-TV operatorsで、自社OS/機器上のNetflixアプリ認証が目的。ブラウザ開発者・個人向け公開申請フォーム・費用は無い。Hailstorm/Self Serve/ScalingはAndroid TV事業者・ISP・ODM向け。Partner Help Centerは制作パートナー向けで再生クライアント申請の入口ではない。Open ConnectはISP向けCDNでDRM情報を保持しない。公開APIは2014-11-14終了。対応ブラウザ一覧掲載が第三者許可の唯一の形だが申請手続き・費用は非公開で個人・小規模ブラウザの前例なし。
- Netflix対応表: iPadはiPadOS 14以降・Safari 14以降・Safariのみ・最大1080p。iPhone/Androidスマホはブラウザ対応なし。判定はUA単独ではなく画面・タッチ等の複合信号とみられ、iPhoneでデスクトップ表示を要求しても再生エラーだった二次実測がある。汎用PC表示の手動ONは通常ブラウザ機能だが、Netflix狙いの自動名乗り切替・信号偽装は利用規約のコンテンツ保護回避禁止に触れるリスクが高く不採用。
- AVPlayer FairPlay: サービスがHLSマニフェスト（skd://）・FPS証明書取得先・鍵エンドポイント・認証方式を提供する場合にだけ証明書→SPC→CKC往復が完結する。FPS配布資格（Account Holder申請・審査、第三者代行不可）を取ってもNetflixの鍵は出ない。Netflix内部マニフェスト/証明書の流用は提供範囲外で不採用。
- Widevine: iOS CDMは2024-01-01にEnd of Life、新規統合は承認されない（CWIPパートナー公表）。Google公式アクセスは法人メール必須＋Master License Agreement前提。castLabs無料EVSは無改変Electron派生（Win/macOS）のみ、カスタムビルドは有償監査（3PL、価格非公開）。デスクトップ版に限ればcastLabs 3PLが正規ルートとして残る。
- PlayReady: Porting Kit金額は二次情報。契約上SL2000は取得可でもNetflixがiOS向けに鍵を出す根拠は無い。Windows内蔵クライアントはWindows版のみ通る。
- FairPlay Streaming: 承認は消費者向け配信サービスを提供するチームのみ、第三者の代理申請は不承認。配信側（KSM）用で受信側CDMにはならない。
- マイナーキーシステム: ChinaDRM/WisePlayは非Huawei端末非対応。Marlin/Intertrust/Verimatrixは配信側multi-DRM。ACCESS NetFrontはWidevine/PlayReady統合済み組み込みブラウザ。Nagravision PRMのNetflix対応実績はNOCSハードウェアroot of trust＋Netflix SDK契約のSTB/TV事業者限定。広く支持されるのはFairPlay/PlayReady/Widevineの3つのみ（CTA WAVE調査）。
- ブラウザベンダー前例: Brave/Opera/Vivaldi/Arcは会社形態＋Widevine CDM＋VMP署名で再生可。Zen/Floorp/Helium/ungoogled-chromiumはライセンス・VMP無しでWin/mac再生不可（LinuxはVMP対象外の例外）。条件は会社形態＋ライセンス＋VMPの3層で、iOS向けブラウザCDM自体が配布されていないためBaccus iOSへ移植不可。
- 結論: 新たに実装で通せる合法ルートは見つからなかった。iOSで合法なのはWKWebView FairPlay受け渡し（iPhone Safari対応公表サービスでは通る見込み、Netflixは対応外で保証なし）と、サービス提供HLSに対するAVPlayer FairPlay委譲のみ。デスクトップ版BaccusではcastLabs 3PL見積もりが残る。

## 最終精査（2026-12-19 23:23指示分）

- AirPlay: AirPlayビデオの正規経路はAVPlayer再生で、GeckoのMSEサンプル列を渡す公開APIは無い。WKWebViewのallowsAirPlayForMediaPlaybackはDRM再生タブで既に有効化済みだが、最終可否はサービス側ポリシー次第。Netflixは2019年4月にiOSアプリのAirPlay対応を終了しており、公式アプリからでも送れない。https://developer.apple.com/airplay/ https://www.macrumors.com/2019/04/05/netflix-app-no-longer-supports-airplay/
- Netflix公式アプリ連携: ユニバーサルリンクが正規形で、外部アプリで開くメニューからnetflix.comの/title/・/watch/のときだけuniversalLinksOnlyで開く形を実装した。nflx://は非公式のため使わない。現行NetflixアプリはiOS 26.0以降要求でiPhone 7には新規インストールできず、実機成立は旧版の有無とサーバー受け付け次第。
- Kodi: InputStream AdaptiveはCDM同梱なしのアダプタで、成立するのはCDMバイナリが存在するOSのみ。InputStream Helper対応OSにiOS/tvOSは含まれず、Netflixアドオンは開発停止・SD限定・iOS/tvOS Not supported。ESN差し替えは端末証明偽装側で不採用。https://github.com/xbmc/inputstream.adaptive/wiki/Integration-DRM
- WASM/Shaka offline/persistent session: WASM自作CDMはClearKey相当以上の証明にならず、Widevine名乗り再実装は抽出済みデバイスアイデンティティ必須で不採用。persistent licenseは縮小・廃止方向で証明の代替にならない。Web Environment IntegrityはGoogleが放棄済み。
- 拡張機能経由: Widevine CDMはブラウザコンポーネントで拡張からkey systemを登録するAPIは無い。Linux向けCDM配置ヘルパーはVMP免除のLinux限定でiOS/Geckoへ転用不可。Firefoxアドオンのバイナリ読み込みはMozillaポリシーで拒否対象。
- 規制: EU代替エンジン制度はiOS 17.4以降・EU内のみ、日本スマホ新法はiOS 26.2以降・日本のみで、どちらもiPhone 7/iOS 15.8.2には届かない。CDM配布・鍵発行を義務づける条項は無く、代替エンジン化はFairPlay入口を失う方向。
- Meta Quest前例: 認められたのはプラットフォーム事業者自身の標準ブラウザで、同じQuest上の第三者ブラウザWolvicではNetflix再生不可。第三者ブラウザ向け公開申請手続きは無い。Vision Pro Safari、Xbox Edgeも同型。
- その他: TV/STB SDK、PWA/TWA/WebView、ゲーム機、HbbTV/TVKeyはいずれも自社コンテンツ向けにOS提供CDMを借りる形までで、既存商用サービスの鍵がBaccusに出る形は無かった。
- 結論: 新たに当たった8角度でも、iPhone 7のBaccus内でNetflix等の鍵が新たに出る合法経路は無かった。実装したのはNetflix公式アプリへのユニバーサルリンク連携のみ。

## 過去ブラウザ網羅調査（2026-12-19 23:27指示分）

- iOSブラウザ（Dolphin、Mercury、Puffin、Coast、Opera Mini/Touch/GX、iCab、Atomic、Sleipnir、Lunascape、Yandex、UC、Aloha、Cake、Orion、Arc Search、Vivaldi、Brave、Edge、Chrome、Firefox iOS、Quetta、Via等）: すべてWebKit/WKWebViewでDRMはOSのFairPlay継承。他プラットフォームのWidevine/PlayReady証明はiOS版へ持ち込まれていない。iPhone上の第三者ブラウザでNetflix等が公式再生できた公表は確認できず。Reynard（自前Gecko）もGecko内CDM登録で実サービス再生した公表が無く同じ壁の先例。Widevine iOS SDKはコンテンツ事業者の自社アプリ組み込み用でブラウザEME用ではなく、2024-01-01 EOL。https://developers.google.com/widevine/drm/overview
- 組み込み/TV/ゲーム機/車載（Opera TV、NetFront、Obigo、Myriad、Blazer、NetSurf、Qt WebEngine、CEF、Electron、Samsung Internet、Huawei WisePlay、MIUI/Vivo/Oppo系、Silk/Fire TV、PlayStation、Xbox、Nintendo Switch、webOS、Tizen、VIDAA、HbbTV、Tesla、Android Automotive）: 通っているものはOS提供型・会社ライセンス型・OEM機器認証型のどれか。Qt WebEngineはCDM非同梱が公式明記。castLabs EVSの第三者VMP署名はデスクトップElectron限定でiOS・Gecko向け同等制度なし。Nintendo SwitchはWidevine非対応でNetflix自体が無く証明なしでは通らない反例。https://doc.qt.io/qt-6.10/qtwebengine-features.html https://github.com/castlabs/electron-releases
- デスクトップ（Primetime Firefox、Silverlight IE/Edge旧版、Safari、Opera Presto、Maxthon、Slimjet、Waterfox、Pale Moon、Basilisk、SeaMonkey、K-Meleon、Midori、Falkon、Konqueror、Epiphany、Qutebrowser、Nyxt、Vimb、Luakit、Surf、w3m/Lynx、Tor、LibreWolf、Floorp、Zen、Arc、Dia、SigmaOS、Sidekick、Wavebox、Station、Min、Mullvad、ungoogled-chromium、Thorium、Cromite）: 会社ライセンス＋VMP型はデスクトップで成立するがWidevine iOS CDM EOLで転用不可。Floorp/Zenはライセンス未取得を公式公表し法人格・費用・Google承認・署名が必要。Thorium等VMPなし同梱型はLinux例外のみでWin/macはNetflix拒否事例あり。Pale Moon/BasiliskはGoogleライセンス拒否でDRM削除。Safari/SigmaOS型のWKWebView経由FairPlayだけが転用可能な合法形で実装済み。https://docs.floorp.app/docs/issue-tracker/drm/ https://github.com/Alex313031/thorium/blob/main/docs/FAQ.md
- クラウドレンダリング型（Puffin、Opera Mini、UC高速化、Silk、Skyfire、Nokia Xpress、Opera Turbo、Google Web Light/Data Saver、Menlo/Authentic8等RBI、Cloudflare Browser Isolation、クラウドゲーミング、VNC型）: サーバー側でNetflix等を復号・再生して映像を送る形が権利者許諾のもとで成立した実績は確認できず。成立例は非DRM変換・圧縮かDRMは端末側再生の形のみ。SkyfireはHuluにブロックされ、Cloudflare RBIはNetflix利用不可を明記。サーバー復号再送はNetflix規約の保護回避・無許諾公演禁止に触れる。費用・運用・Cookie責任の面でもサーバー依存を嫌う方針と合わない。https://81fab744.previews.developers.cloudflare.com/cloudflare-one/remote-browser-isolation/known-limitations/
- 結論: 過去ブラウザを網羅的に漁っても新たに組み込める合法経路は無かった。コード変更なし。詳細は調査ファイル（baccus-drm-past-browsers-2026-12-19.md）。
