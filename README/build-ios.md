# iOSビルド

[トップ](../README.md)

## 対象

- アプリ名: Baccus
- バンドルID: app.kyrokage-ame.baccus
- バージョン: 1.0
- アーキテクチャ: arm64
- 最低iOS: 15.0（`meow.toml`、Info.plistのMinimumOSVersion）
- Web表示: Gecko 162.0自前ビルド実体を同梱
- シェル: `platform/ios/Shell.m`＋`platform/ios/BCGeckoBackend.m`（Objective-C/UIKit、自前実装、Androidと同一UI、SceneDelegate起動）。公式Objective-C/C API（`MainProcessInit`/`ChildProcessInit`/`GeckoViewOpenWindow`）をdlopen+dlsymで呼ぶ
- Gecko 162.0自前ビルド実体を同梱。`Frameworks/XUL`、`lib*.dylib`、`application.ini`を同梱する。
- Reynardのコード・パーツ・ツールバー・設定画面・バイナリは使用していない。参考は構成・組み込み方・考え方のみ。IPA内にReynard本体・OpenIn・GeckoViewバイナリ・libswift系は無い。Helper appex（`PlugIns/Baccus Helper.appex`）と`ts_ptrace_jit`は自前実装
- Tor: Tor静的ライブラリをリンク済み。ONでSOCKS5 127.0.0.1:9050を起動し、Geckoのプロキシ設定でページ通信・DNS・.onionもTor経由になる（[tor.md](tor.md)、実接続）
- 設定「プライバシー」のTorのすぐ下に「JITオフ」がある（既定OFF、再起動後に反映）。ONで`javascript.options.disable_jit`等を切り替え、sm-nojitの新ノーJIT層で実行する。実エンジンでの切替確認である（Gecko 162.0自前ビルド実体を同梱）
- My初期項目はTorとWeb操作99件の合計100件で、Android・デスクトップと同一。全プラットフォームで同じように動作する
- アプリアイコン既定: ホワイト（Info.plistのCFBundlePrimaryIconがAppIconWhite）。代替アイコンはBlack、Blue、Dark、Mono

## 手順

エンジン実体の自前ビルドに必要なもの: Mozilla公式Firefox 162.0ソース、Rust（aarch64-apple-iosターゲット）、Theos系clang、iPhoneOS15.6.sdk、wasi-sdk、ldid。mozconfigは`build/mozconfig.baccus-ios`、SDKオーバーレイは`build/ios-sdk-overlay/`。

```sh
sh scripts/build-gecko-ios.sh
```

`scripts/build-gecko-ios.sh`は`patches/gecko/*.patch`（25件）を162.0ソースへ適用し、`build/mozconfig.baccus-ios`でビルドする。エンジン実体を生成する。

IPAの作成に必要なもの: meow、Theos系clang、iPhoneOS15.6.sdk、ldid、Tor静的ライブラリ（`platform/ios/tor/tor.a`、または環境変数`BACCUS_TOR_A`で指定）、自前ビルドしたGecko 162.0エンジン実体（展開済みディレクトリを環境変数`BACCUS_IOS_ENGINE`で指定）。

```sh
sh scripts/build_ios.sh /path/to/Baccus-v1.0-arm64.ipa
```

`scripts/build_ios.sh`は`meow.toml`の定義で`platform/ios/*.m`と`platform/ios/gecko/BCGecko.m`をビルドし、エンジン実体（XUL、lib*.dylib、Geckoリソース）と自前Helper appex、自前`ts_ptrace_jit`を同梱し、ldidで署名してIPAを作る。IPAにはGecko 162.0自前ビルド実体を同梱する。

## entitlements

本体は`platform/ios/gecko/entitlements.plist`（`platform/ios/entitlements.plist`も同内容）で署名する。主な内容:

- `application-identifier`: app.kyrokage-ame.baccus
- `com.apple.private.security.no-sandbox`、`platform-application`: true
- `dynamic-codesigning`、`get-task-allow`: true
- `com.apple.developer.kernel.increased-memory-limit`、`com.apple.developer.kernel.extended-virtual-addressing`: true
- `com.apple.private.memorystatus`、`com.apple.private.persona-mgmt`: true
- `com.apple.developer.web-browser`: true
- AppDataContainers/MobileDocuments、iokit-user-client-class、mach-lookup例外

Helper appexと`ts_ptrace_jit`はそれぞれ`platform/ios/gecko/Helper/entitlements.plist`、`platform/ios/gecko/ts_ptrace_jit.entitlements.plist`で署名する。TrollStore前提。

## 内容

```sh
unzip -t Baccus-v1.0-arm64.ipa
unzip -l Baccus-v1.0-arm64.ipa
```

内容: `Payload/Baccus.app/Baccus`はarm64、Info.plistのバンドルIDとバージョン1.0、entitlements、`Frameworks/XUL`、`lib*.dylib`、`application.ini`、features.json 444件、home/welcomeを同梱する。

## ライセンス

- Tor: アプリ内`TorNotice.txt`に表示を同梱。
- Gecko/Firefox: MPL-2.0。対応ソースはMozilla公式Firefox 162.0ソースと本リポジトリの`patches/gecko/`（sm-nojit原版・移植版を含む）。Firefox名・ロゴの商標は付与されない。

