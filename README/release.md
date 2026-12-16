# 成果物

[トップ](../README.md)

## 対象ごとのエンジン

対象ごとの構成は[gecko.md](gecko.md)の表である。全対象にGecko 162.0自前ビルド実体を同梱する。PC版UIはWindows、macOS、Linux各形式、Phoshに適用し、PocketMarketOSだけ例外で、同じprofile UIを含め、スマホ版UIそのまま（丸いタスクバーは検索欄を伸ばさずスマホ寸法、サイドバーそのまま）を使う。

- iOS arm64 IPA: 自前シェル（Androidと同一UI、SceneDelegate起動）、Gecko 162.0自前ビルド実体（XUL、`lib*.dylib`、`application.ini`）を同梱する。Reynardのコード・パーツ・ツールバー・設定画面・バイナリは含まない。
- Android arm64 APK: Gecko 162.0自前ビルド実体を同梱。`libxul.so`、`omni.ja`、`libtor.so`、`libbaccus.so`を同梱。
- デスクトップ: Gecko 162.0自前ビルド実体を同梱（Gecko 162.0＋PC版UI）。PC版UIはdesktop-ui/（profile、autoconfig、run-baccus.sh/.bat/.command、Baccus-v1.0-desktop.xpi 388,216 bytes）で、Windows、macOS、Linux各形式、Phoshに適用する。PocketMarketOSだけ例外である。
- iOS arm / arm64e: CGecko 162.0同梱。Gecko 162.0自前ビルド実体を同梱。
- SpiderMonkey js shell（Linux x86_64）: Gecko 162.0ソースにパッチ25件を適用したソースビルド。39,334,016 bytes、新層はcpp-interp比micro幾何平均1.63倍・Octane系幾何平均1.85倍。
- sm-nojitはBaccus作者が以前に作り、未公開だった独自開発物である。原版（ESR 153.9向け）と162.0移植版（`0022`〜`0026`）を区別してソースに同梱する。対象ごとの構成は[gecko.md](gecko.md)の表のとおりである。

## 梱包

```sh
sh scripts/package-linux.sh
sh scripts/build_binaries.sh package
sh scripts/build_binaries.sh verify
xz -t Baccus-v1.0-source.tar.xz
xz -t Baccus-v1.0-binaries.tar.xz
tar -tJf Baccus-v1.0-source.tar.xz
tar -tJf Baccus-v1.0-binaries.tar.xz
```

## 収録内容

- 機能数444、ジャンル数44、パック数44、テーマ拡張24、My初期項目100件（Tor＋Web操作99件）
- READMEリンク切れ0
- IPAの中身: arm64、Info.plist（バンドルID app.kyrokage-ame.baccus、バージョン1.0、MinimumOSVersion 15.0）、features.json 444件、home/welcome同梱、XUL・lib*.dylib・application.iniを同梱、Reynard本体・OpenIn・GeckoViewバイナリ・libswift系なし
- APK: 署名v2/v3検証OK、badging app.kyrokageame.baccus / versionCode 1 / versionName 1.0、arm64ライブラリはlibxul.so、libtor.so、libbaccus.so。features.json 444件、home/welcome同梱
- tar.xz両方の`xz -t`と、中身に他プロジェクトのアプリパーツ（ファイル名にreynardを含むもの、.tipa、旧IPA、他プロジェクト本体）が無いこと
- 対象ごとのエンジン実体・出所・パッチ25件とsm-nojitの適用状態がMANIFESTと[gecko.md](gecko.md)で一致すること

## 現在の仕様（要点）

- UIは白ベース、コンパクト、1行圧縮バー（影なし、プレースホルダなし、青い丸なし）で全プラットフォーム統一。サイドバーにロゴ・アプリ名・バージョンは無く、項目は設定で選べる。Web操作はサイドバー一番下の「My」に初期100件（Tor＋99件）で集約し、ツールバーには固定ボタン（初期RSS）を置く。設定はフルスクリーン。My項目は全プラットフォームで同じように動作する。
- 設定「プライバシー」のTorのすぐ下に「JITオフ」（既定OFF、再起動後に反映）がある。
- ホームページのウィジェットは初期空で、設定で細かく編集できる。ホーム上部は透過ロゴのみ。タブ一覧では「Home Page」と表示し、ファビコンは白背景のアプリアイコン、詳細は`home://page`、アドレス欄は空。サイト表示中はアドレス欄にドメインのみ表示する。
- タブ一覧は横長棒リストに統一。ファビコン実読み込み、現在タブは太い枠、右→左スワイプで削除、左→右スワイプでバックグラウンド停止、「新しいタブ」は最下部。
- スタイルプリセット8種（floating、flat、compact、bottombar、topbar、orion、firefox、cake）と細部調整。テーマ拡張24種とテーマ写真。アプリアイコン既定はホワイトで、テーマとは別に選択できる。
- Welcome pageは4ページの横スワイプ式で、最後の「始める！」でホームが開く。初回起動時のみ表示し、設定Aboutの「About Baccus」で再表示できる。「GitHub」はAbout内に並べて置き、アプリ内で開く。
- 検索エンジンは19種＋カスタムURL。
- 拡張機能は自動インストール→有効化確認→一覧表示、一覧タップで設定ページ。ストア導線の表示は「Firefox」のみで、「Baccusに追加」はFirefox、Chrome、Opera、Safariの各ストアとファイル追加に対応する。詳細は[extensions.md](extensions.md)。
- Tor状態表示と経路は[tor.md](tor.md)。iOSは「接続済み」/「未接続」の2状態表示で、ON時はGeckoプロキシ設定でページ通信・DNS・.onionもTor経由になる（実接続）。
- `ftp://`はAndroid・iOSで自前クライアントが接続し、一覧とダウンロードまで行う。実サーバー接続（[pdf-schemes-dns.md](pdf-schemes-dns.md)）。

