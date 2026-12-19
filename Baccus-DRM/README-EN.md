# Baccus-DRM

Baccus-DRM is the DRM core of Baccus. It is written in C99 and depends only on `stddef.h` and the C library memory functions. The same source is used for Android, iOS, Windows, macOS, Linux, Phosh, PocketMarketOS, and every CPU architecture those run on. In Baccus itself it lives in `core/drm/`; this folder packages the same source set so it can be built and tested on its own.

The core carries its own crypto primitives, because no existing in-tree crypto is linkable from the core on every target (OpenSSL exists only inside the bundled Tor binaries). AES-128 follows FIPS-197, SHA-256 follows FIPS 180-4, HMAC-SHA256 follows RFC 2104, and AES Key Wrap follows RFC 3394.

## Layout

- `src/baccus_drm.h` / `src/baccus_drm.c` — key system registry, CENC decryption, wrapped license issue/verify, ClearKey JWK parsing, PSSH parsing, device key abstraction.
- `src/baccus_aes128.h` / `src/baccus_aes128.c` — AES-128 (FIPS-197). The S-box is derived at key setup; no tables are copied.
- `src/baccus_sha256.h` / `src/baccus_sha256.c` — SHA-256 (FIPS 180-4) and HMAC-SHA256 (RFC 2104).
- `src/baccus_gmp_cdm.h` / `src/baccus_gmp_cdm.c` — GMP CDM session layer (interface version 10 semantics) over the core.
- `src/baccus-drm-manifest.json` — GMP module manifest.
- `scripts/drm_test.c` / `scripts/drm_test.sh` — unit tests and cross-compilation checks.

## Key systems

| Key system | Name | Schemes | Decrypt | License format |
|---|---|---|---|---|
| `org.w3.clearkey` | ClearKey | cenc, cbcs | in core | JWK JSON, oct keys |
| `com.huawei.wiseplay` (alias `com.wiseplay.drm`) | ChinaDRM (WisePlay) | cenc, cbcs | in core | Baccus wrapped license; proprietary license via platform CDM bridge |
| `app.kyrokageame.baccus.drm` | Baccus DRM | cenc, cbcs | in core | Baccus wrapped license |
| `com.widevine.alpha` | Widevine | cenc, cbcs | platform CDM bridge only | platform CDM |
| `com.microsoft.playready` (alias `com.microsoft.playready.recommendation`) | PlayReady | cenc, cbcs | platform CDM bridge only | platform CDM |
| `com.apple.fps` (alias `com.apple.fps.1_0`) | FairPlay | cbcs | platform CDM bridge only | platform CDM |

Registry entries carry the PSSH system ID, session types, capability flags, and maximum robustness, so the EME layer can negotiate `requestMediaKeySystemAccess` configurations from one table.

Advertisement rule for the EME layer: a bridge-only key system, and `com.huawei.wiseplay`, must only be exposed to web content when the corresponding platform CDM bridge is actually present (or, for WisePlay, when the license endpoint issues Baccus wrapped licenses). A proprietary Widevine, PlayReady, FairPlay, or WisePlay license cannot be opened by this core; those CDMs authenticate by certificate and do not release keys to a self-declared client. ClearKey and Baccus DRM work on every target.

## cenc / cbcs decryption

- `cenc`: AES-128-CTR. The IV is 8 bytes (the counter is the IV followed by a 64-bit block counter) or 16 bytes (the full 128-bit counter). Encrypt and decrypt are the same function, `baccus_drm_cenc_crypt`.
- `cbcs`: AES-128-CBC pattern encryption. `crypt_byte_block` / `skip_byte_block` are in 16-byte blocks; 0/0 means full CBC. The CBC chain carries from the last encrypted block across skipped blocks. A trailing partial block (under 16 protected bytes) stays clear. The entry points are `baccus_drm_cbcs_decrypt` and `baccus_drm_cbcs_encrypt`.
- Subsamples: clear ranges pass through. The counter, pattern position, and CBC chain advance over protected bytes only and carry across subsample boundaries.

## Wrapped license format

156 bytes, big-endian. Content keys are never stored or sent in clear; they are wrapped with AES Key Wrap (RFC 3394) under a device key-encryption key.

| Offset | Size | Field |
|---|---|---|
| 0 | 4 | magic `BDL1` |
| 4 | 1 | version (1) |
| 5 | 1 | scheme (1=cenc, 2=cbcs) |
| 6 | 2 | reserved |
| 8 | 16 | key ID |
| 24 | 16 | license ID |
| 40 | 16 | issuer ID |
| 56 | 16 | device ID (all zero = any device) |
| 72 | 8 | not-before, unix seconds |
| 80 | 8 | expires, unix seconds (0 = no expiry) |
| 88 | 4 | policy flags |
| 92 | 4 | max width (0 = unlimited) |
| 96 | 4 | max height (0 = unlimited) |
| 100 | 24 | wrapped content key |
| 124 | 32 | signature over bytes 0..123 |

Policy flags: persistent, offline, HDCP required, output protection. Verification order: format, signature, validity window, revocation (license ID and key ID lists supplied by the caller), device binding, policy (required flags, HDCP, output protection, max resolution), then key unwrap. Unwrap failure (wrong device key) is detected by the RFC 3394 integrity check. Issue is `baccus_drm_license_issue`; verify is `baccus_drm_license_verify`.

## Device key abstraction

`BaccusDrmDevice` is the bridge point to each OS key store. The platform layer supplies callbacks; the core never needs the raw device key.

- `unwrap_key` / `wrap_key` — AES Key Wrap under the device KEK, ideally performed inside the OS key store so the KEK never leaves it.
- `verify_signature` / `sign` — license signature. The built-in software profile is HMAC-SHA256 with a 32-byte issuer key; a platform layer can substitute asymmetric verification (Security framework, Android KeyStore, BCrypt, NSS) behind the same callback without format changes to the signed region.
- `device_id` — stable per-device ID for license binding.

`BaccusDrmSoftwareDevice` is the in-memory implementation for tests and for targets without a usable key store. Key material provisioning (enrollment with a license server) is a platform/EME-layer concern; this core only consumes the callbacks.

Per-OS key store for the callbacks:

- Android: Android KeyStore (StrongBox/TEE where present), AES key with wrap/unwrap purpose.
- iOS / macOS: Keychain and Secure Enclave where available; CryptoKit / Security framework for wrap and signature verification.
- Windows: CNG/BCrypt key storage provider, DPAPI for at-rest wrapping.
- Linux / Phosh / PocketMarketOS: kernel keyring or Secret Service (libsecret) where present, otherwise an app-private file with 0600 permissions feeding the software device.

## Platform CDM bridges

The core does not impersonate a commercial CDM. Where the OS provides a real one, the EME layer bridges to it and the registry entry becomes advertisable; decryption then happens inside the platform CDM, not here.

- Android: `MediaDrm` with the Widevine UUID (`edef8ba9-79d6-4ace-a3c8-27dcd51d21ed`). Open a session, pass PSSH init data, relay the key request to the license server, feed the response back, and hand the session to `MediaCodec` crypto. The security level (L1/L2/L3) comes from `MediaDrm` properties and caps the robustness the EME layer may advertise. ClearKey, ChinaDRM-format, and Baccus DRM content use this core instead, so they also work on devices without Widevine.
- Windows: PlayReady through Media Foundation (`IMFContentDecryptionModule` / `Windows.Media.Protection.PlayReady`), SL2000/SL3000 depending on hardware. Widevine is not an OS component on Windows; do not advertise it there.
- macOS: FairPlay via AVFoundation / WebKit EME where the embedding allows it; Widevine only if a licensed CDM binary is bundled under a Google agreement, which is a licensing decision, not a code path here.
- Linux / Phosh / PocketMarketOS: Widevine only via a licensed CDM binary for the architecture (x86_64/aarch64 exist; arm, riscv64, and LoongArch have none). Without it, advertise ClearKey and Baccus DRM only.
- iOS: Gecko EME reaches ClearKey; FairPlay is not exposed to a third-party Gecko shell, and services such as Netflix route to their native apps even in Safari. Advertise ClearKey, ChinaDRM-format, and Baccus DRM from this core, and let unsupported commercial services fall back to their app. Do not claim Widevine/FairPlay support on iOS.

## GMP CDM form

The core is shaped to load as a Gecko GMP CDM module, the same form as the ClearKey CDM already shipped in the iOS IPA (`gmp-clearkey/0.1/libclearkey.dylib`, manifest `x-cdm-module-versions=4`, `x-cdm-interface-versions=10`, `x-cdm-host-versions=10`). `src/baccus-drm-manifest.json` carries the same version fields for a `gmp-baccus-drm/1.0/` module directory; the library file name follows the platform convention (`libbaccus-drm.dylib` / `.so` / `.dll`).

`src/baccus_gmp_cdm.h` / `src/baccus_gmp_cdm.c` implement the CDM interface version 10 session semantics in C99 over the core, so the Gecko-side shim only forwards calls.

| CDM v10 | Core entry |
|---|---|
| `Initialize` | `baccus_gmp_cdm_initialize` |
| `CreateSessionAndGenerateRequest` | `baccus_gmp_cdm_create_session_and_generate_request` |
| `UpdateSession` | `baccus_gmp_cdm_update_session` |
| `CloseSession` / `RemoveSession` | `baccus_gmp_cdm_close_session` / `baccus_gmp_cdm_remove_session` |
| `Decrypt` | `baccus_gmp_cdm_decrypt` |
| `Destroy` | `baccus_gmp_cdm_destroy` |
| Host `OnSessionMessage` | `BaccusGmpHost.on_session_message` |
| Host `OnSessionKeysChange` | `BaccusGmpHost.on_keys_change` |
| Host `OnExpirationChange` | `BaccusGmpHost.on_expiration_change` |

Session, message, and key-status enum values match the CDM interface. License request messages: ClearKey sends the standard `{"kids":[...],"type":"temporary"}` JSON; Baccus DRM and ChinaDRM-format send `BDR1` + kid count + key IDs, and the license server answers with a wrapped license. Bridge-only key systems are refused at create time, so this module never claims Widevine/PlayReady/FairPlay. Decoder initialization (`InitializeVideoDecoder` and friends) stays with Gecko; this module is decrypt-only, like ClearKey.

## Build

Run the unit tests and cross-compilation checks with the following. `CC` selects the compiler (default `clang`).

```
scripts/drm_test.sh
```

To build the core alone as a static library:

```
clang -std=c99 -Wall -Wextra -Werror -O2 -c src/baccus_drm.c src/baccus_aes128.c src/baccus_sha256.c src/baccus_gmp_cdm.c
ar rcs libbaccus-drm.a baccus_drm.o baccus_aes128.o baccus_sha256.o baccus_gmp_cdm.o
```

To install it as a GMP module, place `src/baccus-drm-manifest.json` in a `gmp-baccus-drm/1.0/` directory and put the shared library in the same directory under the platform-convention name (`libbaccus-drm.dylib` / `.so` / `.dll`).

## Measured results

Results of running `scripts/drm_test.sh`. The unit tests cover published vectors for AES, SHA-256, HMAC, CTR, and CBC; cbcs pattern and subsample behaviour; key wrap cross-checked against OpenSSL; license expiry, tamper, revocation, policy, device binding, and wrong-key rejection; ClearKey parsing; PSSH parsing; registry negotiation; and the GMP session flow for ClearKey and Baccus DRM. The script then cross-compiles the four core sources for every target triple the host clang accepts.

- Unit tests: checks 90, failures 0 (90/90)
- Protocol format tests (`scripts/drm_protocol_test.sh`, Widevine/PlayReady/FairPlay PSSH, init data, license envelopes, robustness negotiation): 161/161, cross 13/13
- GMP shim tests (`scripts/drm_shim_test.sh`, CDM interface version 10 entry points, session round trip and decryption): checks 46, failures 0, 4 exported symbols
- Key system registry: 6 entries
- Cross-compilation: 13/13 targets (`-std=c99 -Wall -Wextra -Werror -O2 -ffreestanding`)

| Target | Total object bytes |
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

## License

Baccus-DRM is MPL-2.0. The full text is in this folder's `LICENSE` (the same as the repository-root `LICENSE`). File-level distinctions are recorded in the repository-root `NOTICE`.

## Own key system and license server

`app.kyrokageame.baccus.drm` is Baccus's own key system. Content providers can distribute with it. The reference license server is `server/baccus_drm_server.py` (Python 3 standard library only); it accepts CDM license requests (`BDR1` plus key IDs) and issues wrapped licenses. It supports key registration, policy (expiry, persistent, offline, HDCP, output protection, maximum resolution), revocation, device binding, and token authentication. Packaging steps are in `server/README.md`, an EME player example is in `examples/player.html`, and `scripts/server_test.py` verifies a server-issued license with the C core.

Existing commercial services only issue keys to CDMs they recognize, so this key system does not play existing services' content. Playback of existing services is handled by handing off to the OS-provided CDM.

## iOS DRM playback tab

On iOS, protected-video services (Netflix, Prime Video, Disney+, TVer, Hulu, U-NEXT, ABEMA, Spotify, DAZN, and others) open in a WKWebView-based DRM playback tab. The tab list, toolbar, address display, back, forward, reload, and close remain Baccus UI. FairPlay certificate and license exchange is handled by WebKit and the service's JS; Baccus never touches keys. The "DRM再生タブ" setting disables it. While Tor is on, tabs do not switch automatically because that traffic would not go through Tor. With desktop mode on, the tab opens with a desktop Safari identity.

WKWebView tabs have separate cookies and storage from Gecko tabs. Services that only offer Widevine / PlayReady do not play in WKWebView either.
