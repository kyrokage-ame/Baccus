# Baccus-DRM

Baccus-DRM は Baccus の DRM コアである。C99 で書かれ、依存は `stddef.h` と C ライブラリのメモリ関数だけである。Android、iOS、Windows、macOS、Linux、Phosh、PocketMarketOS と、それらが動くすべての CPU アーキテクチャで同一ソースを使う。Baccus 本体では `core/drm/` に置かれ、このフォルダは同じソース一式を単体でビルド・テストできる形にまとめたものである。

暗号プリミティブはコア内に持つ。対象すべてでリンクできる既存の暗号ライブラリがツリー内に無いためである（OpenSSL は同梱 Tor バイナリの中にしか無い）。AES-128 は FIPS-197、SHA-256 は FIPS 180-4、HMAC-SHA256 は RFC 2104、AES Key Wrap は RFC 3394 に従う。

## 構成

- `src/baccus_drm.h` / `src/baccus_drm.c` : キーシステム登録表、CENC 復号、wrapped license の発行・検証、ClearKey JWK 解析、PSSH 解析、デバイス鍵抽象化。
- `src/baccus_aes128.h` / `src/baccus_aes128.c` : AES-128（FIPS-197）。S-box は鍵設定時に導出し、表を写していない。
- `src/baccus_sha256.h` / `src/baccus_sha256.c` : SHA-256（FIPS 180-4）と HMAC-SHA256（RFC 2104）。
- `src/baccus_gmp_cdm.h` / `src/baccus_gmp_cdm.c` : コアの上に載る GMP CDM セッション層（インターフェースバージョン 10 のセマンティクス）。
- `src/baccus-drm-manifest.json` : GMP モジュールマニフェスト。
- `scripts/drm_test.c` / `scripts/drm_test.sh` : 単体テストとクロスコンパイル確認。

## キーシステム

| キーシステム | 名称 | 方式 | 復号 | ライセンス形式 |
|---|---|---|---|---|
| `org.w3.clearkey` | ClearKey | cenc, cbcs | コア内 | JWK JSON、oct 鍵 |
| `com.huawei.wiseplay`（別名 `com.wiseplay.drm`） | ChinaDRM (WisePlay) | cenc, cbcs | コア内 | Baccus wrapped license。独自形式ライセンスはプラットフォーム CDM ブリッジ経由 |
| `app.kyrokageame.baccus.drm` | Baccus DRM | cenc, cbcs | コア内 | Baccus wrapped license |
| `com.widevine.alpha` | Widevine | cenc, cbcs | プラットフォーム CDM ブリッジのみ | プラットフォーム CDM |
| `com.microsoft.playready`（別名 `com.microsoft.playready.recommendation`） | PlayReady | cenc, cbcs | プラットフォーム CDM ブリッジのみ | プラットフォーム CDM |
| `com.apple.fps`（別名 `com.apple.fps.1_0`） | FairPlay | cbcs | プラットフォーム CDM ブリッジのみ | プラットフォーム CDM |

登録表の各項目は PSSH system ID、セッション種別、能力フラグ、最大 robustness を持ち、EME 層はこの 1 表から `requestMediaKeySystemAccess` の構成を交渉する。

EME 層への広告規則は次の通りである。ブリッジのみのキーシステムと `com.huawei.wiseplay` は、対応するプラットフォーム CDM ブリッジが実際に存在する場合（WisePlay の場合はライセンスエンドポイントが Baccus wrapped license を発行する場合）にだけ Web コンテンツへ公開する。Widevine、PlayReady、FairPlay、WisePlay の独自形式ライセンスはこのコアでは開けない。それらの CDM は証明書で認証し、自称クライアントへ鍵を渡さないためである。ClearKey と Baccus DRM はすべての対象で動く。

## cenc / cbcs 復号

- `cenc` : AES-128-CTR。IV は 8 バイト（カウンタは IV の後に 64 ビットブロックカウンタ）または 16 バイト（128 ビットカウンタ全体）。暗号化と復号は同一関数 `baccus_drm_cenc_crypt` である。
- `cbcs` : AES-128-CBC パターン暗号化。`crypt_byte_block` / `skip_byte_block` は 16 バイトブロック単位で、0/0 は全面 CBC を意味する。CBC チェーンは最後の暗号化ブロックからスキップブロックを越えて引き継がれる。末尾の端数ブロック（保護バイト 16 未満）は平文のまま残る。入口は `baccus_drm_cbcs_decrypt` と `baccus_drm_cbcs_encrypt` である。
- サブサンプル : 平文範囲はそのまま通す。カウンタ、パターン位置、CBC チェーンは保護バイトの上だけを進み、サブサンプル境界を越えて引き継がれる。

## wrapped license 形式

156 バイト、ビッグエンディアン。コンテンツ鍵は平文で保存も送信もせず、デバイス鍵暗号化鍵の下で AES Key Wrap（RFC 3394）により包む。

| オフセット | サイズ | フィールド |
|---|---|---|
| 0 | 4 | マジック `BDL1` |
| 4 | 1 | バージョン（1） |
| 5 | 1 | 方式（1=cenc、2=cbcs） |
| 6 | 2 | 予約 |
| 8 | 16 | 鍵 ID |
| 24 | 16 | ライセンス ID |
| 40 | 16 | 発行者 ID |
| 56 | 16 | デバイス ID（全ゼロは任意のデバイス） |
| 72 | 8 | not-before、unix 秒 |
| 80 | 8 | expires、unix 秒（0 は期限なし） |
| 88 | 4 | ポリシーフラグ |
| 92 | 4 | 最大幅（0 は無制限） |
| 96 | 4 | 最大高さ（0 は無制限） |
| 100 | 24 | 包まれたコンテンツ鍵 |
| 124 | 32 | バイト 0..123 への署名 |

ポリシーフラグは persistent、offline、HDCP required、output protection である。検証順序は形式、署名、有効期間、失効（呼び出し側が渡すライセンス ID と鍵 ID の一覧）、デバイス束縛、ポリシー（必須フラグ、HDCP、出力保護、最大解像度）、鍵の展開の順である。展開の失敗（デバイス鍵の不一致）は RFC 3394 の完全性検査で検出する。発行は `baccus_drm_license_issue`、検証は `baccus_drm_license_verify` である。

## デバイス鍵抽象化

`BaccusDrmDevice` が各 OS の鍵ストアへのブリッジ点である。プラットフォーム層がコールバックを渡し、コアは生のデバイス鍵を必要としない。

- `unwrap_key` / `wrap_key` : デバイス KEK の下での AES Key Wrap。KEK が鍵ストアの外へ出ないよう、OS 鍵ストアの中で実行する形が本来の使い方である。
- `verify_signature` / `sign` : ライセンス署名。組み込みソフトウェアプロファイルは 32 バイト発行者鍵による HMAC-SHA256 で、プラットフォーム層は署名対象範囲の形式を変えずに非対称検証（Security framework、Android KeyStore、BCrypt、NSS）を同じコールバックの後ろへ差し替えられる。
- `device_id` : ライセンス束縛用の安定したデバイス ID。

`BaccusDrmSoftwareDevice` はメモリ内実装で、テストと、使える鍵ストアが無い対象で使う。鍵素材の配備（ライセンスサーバーへの登録）はプラットフォーム／EME 層の担当であり、このコアはコールバックを消費するだけである。

コールバックの後ろに置く OS 別鍵ストアは次の通りである。

- Android : Android KeyStore（あれば StrongBox/TEE）。wrap/unwrap 用途の AES 鍵。
- iOS / macOS : Keychain と、あれば Secure Enclave。wrap と署名検証は CryptoKit / Security framework。
- Windows : CNG/BCrypt 鍵ストレージプロバイダ、保存時の包みは DPAPI。
- Linux / Phosh / PocketMarketOS : カーネルキーリング、またはあれば Secret Service（libsecret）。どちらも無い場合は 0600 権限のアプリ専用ファイルからソフトウェアデバイスへ渡す。

## プラットフォーム別ブリッジ

コアは商用 CDM を名乗らない。OS が本物の CDM を提供する対象では EME 層がそこへブリッジし、登録表の項目が広告可能になる。その場合の復号はこのコアではなくプラットフォーム CDM の中で行われる。

- Android : Widevine UUID（`edef8ba9-79d6-4ace-a3c8-27dcd51d21ed`）による `MediaDrm`。セッションを開き、PSSH 初期データを渡し、鍵要求をライセンスサーバーへ中継し、応答を戻し、セッションを `MediaCodec` の暗号へ渡す。セキュリティレベル（L1/L2/L3）は `MediaDrm` のプロパティから得て、EME 層が広告できる robustness の上限になる。ClearKey、ChinaDRM 形式、Baccus DRM のコンテンツはこのコアを使うため、Widevine が無い端末でも動く。
- Windows : Media Foundation（`IMFContentDecryptionModule` / `Windows.Media.Protection.PlayReady`）経由の PlayReady。ハードウェアにより SL2000/SL3000。Widevine は Windows の OS 部品ではないため、Windows では広告しない。
- macOS : 組み込み形態が許す範囲で AVFoundation / WebKit EME 経由の FairPlay。Widevine は Google との契約の下でライセンス済み CDM バイナリを同梱する場合のみであり、これはコード経路ではなくライセンス判断である。
- Linux / Phosh / PocketMarketOS : Widevine はアーキテクチャ向けのライセンス済み CDM バイナリがある場合のみ（x86_64/aarch64 にはあり、arm、riscv64、LoongArch には無い）。無い場合は ClearKey と Baccus DRM だけを広告する。
- iOS : Gecko EME が到達するのは ClearKey である。FairPlay は第三者 Gecko シェルへ公開されず、Netflix のようなサービスは Safari でも自社アプリへ誘導する。このコアからは ClearKey、ChinaDRM 形式、Baccus DRM を広告し、対応しない商用サービスはそのアプリへフォールバックさせる。iOS で Widevine/FairPlay 対応とは言わない。

## GMP CDM 形式

コアは Gecko の GMP CDM モジュールとして読み込まれる形になっている。iOS IPA に同梱済みの ClearKey CDM（`gmp-clearkey/0.1/libclearkey.dylib`、マニフェスト `x-cdm-module-versions=4`、`x-cdm-interface-versions=10`、`x-cdm-host-versions=10`）と同じ形式である。`src/baccus-drm-manifest.json` は `gmp-baccus-drm/1.0/` モジュールディレクトリ向けに同じバージョン項目を持ち、ライブラリファイル名はプラットフォーム慣習に従う（`libbaccus-drm.dylib` / `.so` / `.dll`）。

`src/baccus_gmp_cdm.h` / `src/baccus_gmp_cdm.c` は CDM インターフェースバージョン 10 のセッションセマンティクスをコアの上に C99 で実装し、Gecko 側シムは呼び出しを転送するだけである。

| CDM v10 | コア入口 |
|---|---|
| `Initialize` | `baccus_gmp_cdm_initialize` |
| `CreateSessionAndGenerateRequest` | `baccus_gmp_cdm_create_session_and_generate_request` |
| `UpdateSession` | `baccus_gmp_cdm_update_session` |
| `CloseSession` / `RemoveSession` | `baccus_gmp_cdm_close_session` / `baccus_gmp_cdm_remove_session` |
| `Decrypt` | `baccus_gmp_cdm_decrypt` |
| `Destroy` | `baccus_gmp_cdm_destroy` |
| ホスト `OnSessionMessage` | `BaccusGmpHost.on_session_message` |
| ホスト `OnSessionKeysChange` | `BaccusGmpHost.on_keys_change` |
| ホスト `OnExpirationChange` | `BaccusGmpHost.on_expiration_change` |

セッション、メッセージ、鍵状態の列挙値は CDM インターフェースに一致する。ライセンス要求メッセージは、ClearKey が標準の `{"kids":[...],"type":"temporary"}` JSON を送り、Baccus DRM と ChinaDRM 形式は `BDR1` + kid 数 + 鍵 ID を送り、ライセンスサーバーが wrapped license で応答する。ブリッジのみのキーシステムは生成時に拒否されるため、このモジュールが Widevine/PlayReady/FairPlay を名乗ることはない。デコーダ初期化（`InitializeVideoDecoder` など）は Gecko 側に残り、このモジュールは ClearKey と同じく復号専用である。

## ビルド

単体テストとクロスコンパイル確認は次で実行する。`CC` でコンパイラを指定できる（既定は `clang`）。

```
scripts/drm_test.sh
```

コアだけを静的ライブラリにする場合は次の通りである。

```
clang -std=c99 -Wall -Wextra -Werror -O2 -c src/baccus_drm.c src/baccus_aes128.c src/baccus_sha256.c src/baccus_gmp_cdm.c
ar rcs libbaccus-drm.a baccus_drm.o baccus_aes128.o baccus_sha256.o baccus_gmp_cdm.o
```

GMP モジュールとして置く場合は、`src/baccus-drm-manifest.json` を `gmp-baccus-drm/1.0/` ディレクトリへ入れ、同じディレクトリへプラットフォーム慣習の名前（`libbaccus-drm.dylib` / `.so` / `.dll`）で共有ライブラリを置く。

## 実測値

`scripts/drm_test.sh` の実行結果である。単体テストは公開ベクタ（AES、SHA-256、HMAC、CTR、CBC）、cbcs パターンとサブサンプルの挙動、OpenSSL と照合した鍵包み、ライセンスの期限・改変・失効・ポリシー・デバイス束縛・誤鍵拒否、ClearKey 解析、PSSH 解析、登録表交渉、ClearKey と Baccus DRM の GMP セッション流を通す。その後、コア 4 ソースをホスト clang が受け付ける全対象トリプルへクロスコンパイルする。

- 単体テスト : checks 90、failures 0（90/90）
- プロトコル形式テスト（`scripts/drm_protocol_test.sh`、Widevine/PlayReady/FairPlay の PSSH・init data・ライセンス封筒・robustness 交渉）: 161/161、クロス 13/13
- GMP シムテスト（`scripts/drm_shim_test.sh`、CDM interface version 10 の入口とセッション往復・復号）: checks 46、failures 0、エクスポート 4 シンボル
- キーシステム登録表 : 6 件
- クロスコンパイル : 13/13 対象成功（`-std=c99 -Wall -Wextra -Werror -O2 -ffreestanding`）

| 対象 | オブジェクト合計バイト数 |
|---|---|
| aarch64-linux-gnu | 31640 |
| x86_64-linux-gnu | 34496 |
| armv7-linux-gnueabihf | 29112 |
| i686-linux-gnu | 30000 |
| riscv64-linux-gnu | 58024 |
| loongarch64-linux-gnu | 54712 |
| aarch64-apple-ios | 27640 |
| armv7-apple-ios | 23676 |
| arm64-apple-darwin | 27744 |
| x86_64-apple-darwin | 27016 |
| x86_64-pc-windows-msvc | 34175 |
| aarch64-pc-windows-msvc | 29217 |
| i686-pc-windows-msvc | 32860 |

## ライセンス

Baccus-DRM は MPL-2.0 である。全文はこのフォルダの `LICENSE`（リポジトリ直下の `LICENSE` と同じ）。ファイル単位の区別はリポジトリ直下の `NOTICE` に書く。

## 独自キーシステムとライセンスサーバー

`app.kyrokageame.baccus.drm` は Baccus 独自のキーシステムである。コンテンツ提供者はこのキーシステムで配信できる。参照ライセンスサーバーは `server/baccus_drm_server.py`（Python 3 標準ライブラリのみ）にあり、CDM のライセンス要求（`BDR1` + 鍵 ID 列）を受けて wrapped license を発行する。鍵登録、ポリシー（有効期間、persistent、offline、HDCP、出力保護、最大解像度）、失効、デバイス束縛、トークン認証を持つ。コンテンツのパッケージング手順は `server/README.md`、EME プレイヤー例は `examples/player.html` にある。サーバー発行ライセンスを C コアで検証するテストは `scripts/server_test.py` である。

既存の商用サービスは自社の認めた CDM にしか鍵を出さないため、この独自キーシステムで既存サービスのコンテンツは再生できない。既存サービスの再生は OS 提供 CDM への受け渡しが担う。

## iOS の DRM 再生タブ

iOS 版は保護付き動画サービス（Netflix、Prime Video、Disney+、TVer、Hulu、U-NEXT、ABEMA、Spotify、DAZN 等）を検出すると、そのタブを WKWebView ベースの DRM 再生タブで開く。タブ一覧、ツールバー、アドレス表示、戻る、進む、再読み込み、閉じるは Baccus 側の UI のまま効く。FairPlay の証明書取得とライセンス往復は WebKit とサービスの JS が処理し、Baccus は鍵に触らない。設定「DRM再生タブ」で無効化できる。Tor がオンの間は通信が Tor 経由にならないため自動切り替えしない。PC 表示がオンのときはデスクトップ Safari の名乗りで開く。

WKWebView タブは Gecko タブと Cookie とストレージが分離される。Widevine / PlayReady のみを用意するサービスは WKWebView でも再生できない。
