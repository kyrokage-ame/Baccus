# Gecko iOS 自前ビルド

2026-12-15。Mozilla公式162.0ソース（engine-src/firefox-162.0）＋Baccusパッチ。
配布物由来バイナリは使わない。Reynardは参考のみでコード・バイナリ不使用。

## mozconfig

正本: build/mozconfig.baccus-ios（パッチ0020で .mozconfig.baccus-ios にも反映）。

- mobile/ios、aarch64-apple-ios、--enable-ios-target=15.0
- -Os、debug/debug-symbols/tests/crashreporter/updater無効
- jemalloc、hardening、linker=lld、sandbox無効（0016/0017と整合）
- LTOは入れない。メモリ約7GB・4コアでXULのLTOリンクはOOMの危険が大きく、
  旧mozconfigの --enable-lto=cross と存在しない --enable-strip は外した
- clang-pluginは付けない（clang C++ヘッダ不在）
- objdirは @TOPSRCDIR@/../obj-baccus-ios、MOZ_MAKE_FLAGS=-j2

## ツールチェーン

- clang/clang++/ld64.lld/llvm-ar等 23.1.8（/usr/lib/llvm-23/bin、
  theos toolchainのclangは同じ実体へのラッパ）
- SDK: theos iPhoneOS15.6.sdk（SDKSettings上の版は15.5）。
  usr/include/xpc/xpc.h が無いため build/ios-sdk-overlay/usr/include/xpc/xpc.h
  （公開API宣言を自前作成、libSystem.B.tbdのシンボルと照合）を補完。
  C++/ObjC++でコンパイル＋リンク確認済み
- Rust: rustc/cargo 1.100.1、cbindgen 0.29.4、aarch64-apple-ios target追加済み
  （engine-src/rustup、engine-src/cargo）。SDKROOTと
  IPHONEOS_DEPLOYMENT_TARGET=15.0 を渡す
- Node v24.22.1、Python 3.12.3
- nasm/yasm/ninja等: engine-src/host-tools/bin（別担当構築）をPATH先頭に置く
- WASI: wasmサンドボックス用に wasi-sdk 25.0 を ~/workspace/tools/wasi に取得。
  WASI_SYSROOTとWASM_CC/WASM_CXX（wasi-sdk同梱clang 19.1.5）を指定。
  sysroot単体＋clang 23ではwasm compiler-rt builtinsが無くconfigureで落ちる
- ld64.lldの -platform_version は configureが付ける -mios-version-min=15.0
  からclangドライバが生成する（実測: minos 15.0、sdk 15.5）。追加ラッパ不要

## パッチ

- 0001〜0015: 既存Baccusパッチ（適用済み確認）
- 0016〜0018: iOS 15対応（別担当）。0016のtoolchain.configure変更
  （ios target既定15.0、SDK最小15.5）は0020と重複したため0020側を
  mozconfigのみに削り、順序適用で競合しない形にした
- 0020: .mozconfig.baccus-ios を正本mozconfigに更新
- 0017は適用後にNSExtension自前宣言が追加された版へ差し替わったため、
  ipc/glue/ExtensionKitUtils.mm に宣言を追加し、0016〜0018とも
  reverse-checkが通る状態にした

## configureの壁と回避

1. SDK version 15.5 too old（18.4要求）→ 0016で最小15.5・既定target 15.0
2. wasi headersなし → wasi-sdk 25.0取得、WASI_SYSROOT指定
3. wasm linkerがlibclang_rt.builtins.aを見つけられない →
   WASM_CC/WASM_CXXをwasi-sdk同梱clangに指定
4. 結果: Configure complete（約1分30秒）。target aarch64-apple-ios、
   -isysroot iPhoneOS15.6.sdk -mios-version-min=15.0、wasmサンドボックス有効
   （graphite/ogg/hunspell/expat/woff2/soundtouch）

## 再現手順

scripts/build-gecko-ios.sh を実行する。パッチ適用（適用済みはskip）、
xpcヘッダ補完、rust target追加、mach configure、mach build -j2 まで行う。
前提: engine-src/firefox-162.0、engine-src/rustup+cargo、
engine-src/host-tools、~/workspace/tools/theos、~/workspace/tools/wasi。

## ビルド結果

- 2026-12-16、mach build完走（build-ios-43.log、MACH_BUILD_EXIT=0）。
  XUL 254,786,736 bytes、sha256
  4c89b28b0f4189093375d9b027bdca18bcc28f13f9ea242eaeedd422b7c72882。
- 追加修正0034（XPCConnectionFromNSXPC自前実装と
  ReportJITStatusForChild/KillContentProcesses/XPCConnectionFromNSXPCの
  export追加）後に再リンク完走（build-ios-44.log、MACH_BUILD_EXIT=0）。
  XUL 254,803,816 bytes、sha256
  e870d68946725c33b847b07b440b2135d9e573957b816a283c0eb0aa14824d14。
  Mach-O arm64 dylib、platform ios、minos 15.0、sdk 15.5。
  MainProcessInit/ChildProcessInit/GeckoViewOpenWindow/
  ReportJITStatusForChild/KillContentProcesses/XPCConnectionFromNSXPC
  export確認済み。Reynard文字列0件。
- iOS 15 SDK/libc++対応パッチ0027〜0034を追加した。
  0027 VideoToolbox、0028 libc++ ranges等、0029 CoreVideo、
  0030 IOKit/fileport、0031 ANGLE SDK下限、0032 llama.cpp Metal、
  0033 xpc_connection_t型、0034 XPCブリッジとexport。
- mozconfigに--disable-releaseと--disable-cargo-incrementalを追加した。
  release既定ではRustがembed-bitcodeとcodegen-units=1になり
  rustcがOOMで落ちるため。Cargo.tomlのprofile.releaseは
  opt-level 1、firefox-on-gleanとstyleはopt-level 0・codegen-units 16。
  scripts/build-gecko-ios.shが冪等に適用する。
- configure時に取り込まれるRUSTFLAGSは-C debuginfo=0のみにすること。
  -C opt-level=s -C codegen-units=4が入るとCargo.tomlの
  パッケージ別profileを上書きし、style/firefox-on-gleanがOOMで落ちる。
- 通常手順はscripts/build-gecko-ios.sh（mach build -j2、cargo jobs 2）。
  今回の完走は他対象停止下でmach build -j4、cargo jobs 2で実行した。
- IPAはscripts/build_ios.shで生成する。meowでシェルをビルドし、
  自前ビルドdist/binをFrameworks/GeckoView.framework/Frameworksへ、
  XULとlib*.dylibをFrameworks直下へ入れ、Helperとts_ptrace_jitを
  コンパイルし、ldidで署名してzipする。tor.aは既製xcframework由来の
  入力をリンクする（Geckoエンジンではない）。
- iOS arm/arm64eはRustターゲットarmv7-apple-iosと
  arm64e-apple-iosが存在しないためエンジンビルド不可。シェルのみ。
