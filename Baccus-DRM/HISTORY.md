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
