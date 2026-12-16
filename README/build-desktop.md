# デスクトップと全バイナリ

[トップ](../README.md)

## デスクトップの構成

- エンジン: なし（Gecko 162.0＋PC版UI）。軽量プロファイルはdefaults/prefとprofile/user.jsで適用する。対象ごとの構成は[gecko.md](gecko.md)の表に書く。全対象にGecko 162.0自前ビルド実体を同梱する。
- 公式Firefoxビルドは使わない。対象ごとの構成は[gecko.md](gecko.md)に記録し、全対象はGecko 162.0自前ビルド実体を同梱と明記する。
- Baccus拡張: `profile/extensions/baccus@kyrokage-ame.xpi`。設定画面、444機能、テーマ、スタイル、アイコン、ユーザースクリプト、サイドバー、My（初期100件）、固定ボタンを担う。
- 未署名拡張は恒久インストールされないため、Baccus拡張はautoconfig（baccus.cfg）経由で起動のたびに再インストールされる。Gecko 162.0自前ビルド実体を同梱のため。
- 拡張機能のポップアップと設定ページはGecko標準の表示方法を使う。ファイルからの拡張追加はabout:addons経由。設定画面のストア導線の表示は「Firefox」のみ。
- Tor: Tor Project公式expert bundle 16.0.4（Tor 0.4.9.18）を対象ごとに同梱する。プラガブルトランスポートを同梱し、ブリッジ接続と直接接続に対応する。Torのすぐ下に「JITオフ」（既定OFF、再起動後に反映）がある。
- ホームページ（タブ一覧表示「Home Page」、詳細`home://page`、アドレス欄は空）、アドレス表示、検索エンジン19種＋カスタムURL、About/GitHub配置、テーマ写真はモバイル版と共通（[../README.md](../README.md)、[ui.md](ui.md)）。

## Cシェル

`platform/desktop/main.c`は`core/`と`ui/`を使うCプログラムで、Gecko 162.0エンジン実体と組み合わせて動作する。

```sh
./build/baccus --version
./build/baccus --features
./build/baccus --genres
./build/baccus --layout 375 667
./build/baccus --normalize example.com
```

## Make / CMake

```sh
cmake -S . -B build -DCMAKE_BUILD_TYPE=Release
cmake --build build --config Release
```

## 全バイナリ梱包

```sh
sh scripts/build_binaries.sh package
```

`package`はstagingの`binaries/`からMANIFEST.txtを生成し、他プロジェクトのアプリパーツ（ファイル名にreynardを含むもの、.tipa、IPA内の他プロジェクト本体・OpenIn・GeckoViewバイナリ・libswift系）が残っていれば停止する。iOSエンジン実体（XUL、lib*.dylib、Geckoリソース）は対象に含める。そのうえで`Baccus-v1.0-source.tar.xz`と`Baccus-v1.0-binaries.tar.xz`を生成し、`xz -t`で確認する。ソース側は`build/`、`.build/`、`.git/`、`__pycache__`等を除外する。MANIFESTには対象ごとのエンジン実体・出所・パッチ適用状態・sm-nojit適用状態を記録し、記録済みのまま出荷しない。

シェルバイナリ自体の再ビルドは次で行う（zig、NDK、Theos系clang等が必要）。

```sh
sh scripts/build_binaries.sh shell
```

## 対象

対象ごとのエンジン実体は[gecko.md](gecko.md)の表が正である。全対象にGecko 162.0自前ビルド実体を同梱する。PC版UIはWindows、macOS、Linux各形式、Phoshに適用し、PocketMarketOSだけ例外である。

- Android: arm64（APK、Gecko 162.0自前ビルド実体を同梱）、arm・x86・x86_64（CGecko 162.0同梱、Gecko 162.0自前ビルド実体を同梱）
- iOS: arm64（IPA、自前シェル、Gecko 162.0自前ビルド実体を同梱）、arm・arm64e（CGecko 162.0同梱、Gecko 162.0自前ビルド実体を同梱）
- Windows: x86-64、x86、arm64（Gecko 162.0＋PC版UI、Gecko 162.0自前ビルド実体を同梱）
- macOS: arm64、x86-64（Gecko 162.0＋PC版UI、Gecko 162.0自前ビルド実体を同梱）
- Linux: x86-64、arm64、x86、arm、riscv64、loongarch64（Gecko 162.0＋PC版UI、Gecko 162.0自前ビルド実体を同梱）



