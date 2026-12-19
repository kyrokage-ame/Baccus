# Baccus DRM core

C99, no dependencies beyond `stddef.h` and the C library memory functions.
Same source for Android, iOS, Windows, macOS, Linux, Phosh, PocketMarketOS
and every CPU architecture those run on.

## Files

- `baccus_drm.h` / `baccus_drm.c` — key system registry, CENC decryption,
  wrapped license issue/verify, ClearKey JWK parsing, PSSH parsing,
  device key abstraction.
- `baccus_aes128.h` / `baccus_aes128.c` — AES-128 (FIPS-197), implemented
  from the specification; S-box derived at key setup, no tables copied.
- `baccus_sha256.h` / `baccus_sha256.c` — SHA-256 (FIPS 180-4) and
  HMAC-SHA256 (RFC 2104).
- `baccus_gmp_cdm.h` / `baccus_gmp_cdm.c` — GMP CDM session layer
  (interface version 10 semantics) over the core.
- `gmp_shim/baccus_cdm_abi.h` — CDM interface version 10 ABI definitions
  (enum values, struct layout, virtual function order) written for this
  module; no Mozilla header is included or copied.
- `gmp_shim/baccus_cdm_shim.cpp` — exported `InitializeCdmModule_4`,
  `CreateCdmInstance`, `DeinitializeCdmModule` and `GetCdmVersion`, plus
  the C++ vtable wrapper forwarding to the session layer.
- `baccus-drm-manifest.json` — GMP module manifest template.

No existing in-tree crypto is linkable from the core on every target
(OpenSSL exists only inside the bundled Tor binaries), so the core carries
its own. Verified against published vectors by `scripts/drm_test.sh`.

## Key systems

| Key system | Name | Schemes | Decrypt | License format |
|---|---|---|---|---|
| `org.w3.clearkey` | ClearKey | cenc, cbcs | in core | JWK JSON, oct keys |
| `com.huawei.wiseplay` (alias `com.wiseplay.drm`) | ChinaDRM (WisePlay) | cenc, cbcs | in core | Baccus wrapped license |
| `app.kyrokageame.baccus.drm` | Baccus DRM | cenc, cbcs | in core | Baccus wrapped license |
| `com.widevine.alpha` | Widevine | cenc, cbcs | platform CDM bridge only | platform CDM |
| `com.microsoft.playready` (alias `.recommendation`) | PlayReady | cenc, cbcs | platform CDM bridge only | platform CDM |
| `com.apple.fps` (alias `com.apple.fps.1_0`) | FairPlay | cbcs | platform CDM bridge only | platform CDM |

Registry entries carry the PSSH system ID, session types, capability flags
and maximum robustness, so the EME layer can negotiate
`requestMediaKeySystemAccess` configurations from one table.

Advertisement rule for the EME layer: a bridge-only key system, and
`com.huawei.wiseplay`, must only be exposed to web content when the
corresponding platform CDM bridge is actually present (or, for WisePlay,
the license endpoint issues Baccus wrapped licenses). A proprietary
Widevine/PlayReady/FairPlay/WisePlay license cannot be opened by this core;
those CDMs authenticate by certificate and do not release keys to a
self-declared client. ClearKey and Baccus DRM work everywhere.

## CENC

- `cenc`: AES-128-CTR. IV 8 bytes (counter is IV followed by a 64-bit
  block counter) or 16 bytes (full 128-bit counter). Encrypt and decrypt
  are the same function.
- `cbcs`: AES-128-CBC pattern encryption. `crypt_byte_block` /
  `skip_byte_block` in 16-byte blocks; 0/0 means full CBC. The CBC chain
  carries from the last encrypted block across skipped blocks. A trailing
  partial block (under 16 protected bytes) stays clear.
- Subsamples: clear ranges pass through. Counter, pattern position and CBC
  chain advance over protected bytes only and carry across subsample
  boundaries.

## Wrapped license format

156 bytes, big-endian. Content keys are never stored or sent in clear;
they are wrapped with AES Key Wrap (RFC 3394) under a device key-encryption
key.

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

Policy flags: persistent, offline, HDCP required, output protection.
Verification order: format, signature, validity window, revocation
(license ID and key ID lists supplied by the caller), device binding,
policy (required flags, HDCP, output protection, max resolution), then
key unwrap. Unwrap failure (wrong device key) is detected by the RFC 3394
integrity check.

## Device key abstraction

`BaccusDrmDevice` is the bridge point to each OS key store. The platform
layer supplies callbacks; the core never needs the raw device key:

- `unwrap_key` / `wrap_key` — AES Key Wrap under the device KEK, ideally
  performed inside the OS key store so the KEK never leaves it.
- `verify_signature` / `sign` — license signature. Built-in software
  profile is HMAC-SHA256 with a 32-byte issuer key; a platform layer can
  substitute asymmetric verification (Security framework, Android
  KeyStore, BCrypt, NSS) behind the same callback without format changes
  to the signed region.
- `device_id` — stable per-device ID for license binding.

`BaccusDrmSoftwareDevice` is the in-memory implementation for tests and
for targets without a usable key store. Key material provisioning
(enrollment with a license server) is a platform/EME-layer concern; this
core only consumes the callbacks.

Per-OS key store for the callbacks:

- Android: Android KeyStore (StrongBox/TEE where present), AES key with
  wrap/unwrap purpose.
- iOS / macOS: Keychain + Secure Enclave where available; CryptoKit /
  Security framework for wrap and signature verification.
- Windows: CNG/BCrypt key storage provider, DPAPI for at-rest wrapping.
- Linux / Phosh / PocketMarketOS: kernel keyring or Secret Service
  (libsecret) where present, otherwise an app-private file with 0600
  permissions feeding the software device.

## Platform CDM bridges (design)

The core does not impersonate a commercial CDM. Where the OS provides a
real one, the EME layer bridges to it and the registry entry becomes
advertisable; decryption then happens inside the platform CDM, not here.

- Android: `MediaDrm` with the Widevine UUID
  (`edef8ba9-79d6-4ace-a3c8-27dcd51d21ed`). Open a session, pass PSSH init
  data, relay the key request to the license server, feed the response
  back, and hand the session to `MediaCodec` crypto. Security level
  (L1/L2/L3) comes from `MediaDrm` properties and caps the robustness the
  EME layer may advertise. ClearKey, ChinaDRM-format and Baccus DRM
  content use this core instead, so they also work on devices without
  Widevine.
- Windows: PlayReady through Media Foundation (`IMFContentDecryptionModule`
  / `Windows.Media.Protection.PlayReady`), SL2000/SL3000 depending on
  hardware. Widevine is not an OS component on Windows; do not advertise
  it there.
- macOS: FairPlay via AVFoundation / WebKit EME where the embedding
  allows it; Widevine only if a licensed CDM binary is bundled under a
  Google agreement, which is a licensing decision, not a code path here.
- Linux / Phosh / PocketMarketOS: Widevine only via a licensed CDM
  binary for the architecture (x86_64/aarch64 exist; arm, riscv64 and
  LoongArch have none). Without it, advertise ClearKey and Baccus DRM
  only.
- iOS: Gecko EME reaches ClearKey; FairPlay is not exposed to a
  third-party Gecko shell, and services such as Netflix route to their
  native apps even in Safari. Advertise ClearKey, ChinaDRM-format and
  Baccus DRM from this core, and let unsupported commercial services fall
  back to their app. Do not claim Widevine/FairPlay support on iOS.

## GMP CDM form

The core is shaped to load as a Gecko GMP CDM module, the same form as the
ClearKey CDM already shipped in the iOS IPA
(`gmp-clearkey/0.1/libclearkey.dylib`, manifest
`x-cdm-module-versions=4`, `x-cdm-interface-versions=10`,
`x-cdm-host-versions=10`). `baccus-drm-manifest.json` carries the same
version fields for a `gmp-baccus-drm/1.0/` module directory; the library
file name follows the platform convention (`libbaccus-drm.dylib` /
`.so` / `.dll`).

`baccus_gmp_cdm.h` / `baccus_gmp_cdm.c` implement the CDM interface
version 10 session semantics in C99 over the core, so the Gecko-side shim
only forwards calls:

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

Session, message and key-status enum values match the CDM interface.
License request messages: ClearKey sends the standard
`{"kids":[...],"type":"temporary"}` JSON; Baccus DRM and ChinaDRM-format
send `BDR1` + kid count + key IDs, and the license server answers with a
wrapped license. Bridge-only key systems are refused at create time, so
this module never claims Widevine/PlayReady/FairPlay. Decoder
initialization (`InitializeVideoDecoder` and friends) stays with Gecko;
this module is decrypt-only, like ClearKey.

The shim in `gmp_shim/` implements the module entry points and the
interface version 10 vtable. It is decrypt-only: decoder initialization
returns `kInitializationError` and decrypt-and-decode returns
`kDecodeError`, so Gecko decrypts through `Decrypt` and decodes with its
own decoders. Session events are ordered the way the host expects: the
new-session promise resolves before the license request message, and key
changes and expiration are delivered before the update promise resolves.
`LoadSession` and `SetServerCertificate` are rejected as not supported;
persistent sessions live in memory only. `GetStatusForPolicy` resolves
usable only when no HDCP version is required.

Wrapped-license key material reaches the shim through the software
device only when `BACCUS_DRM_KEK_HEX` (16 bytes hex),
`BACCUS_DRM_ISSUER_KEY_HEX` (32 bytes hex) and optionally
`BACCUS_DRM_DEVICE_ID_HEX` (16 bytes hex) are set in the process
environment. Without them the module has no trust anchor and
wrapped-license updates fail, while ClearKey still works. OS key store
provisioning (Keychain, Android KeyStore) is not wired up yet.

The iOS build (`scripts/build_ios.sh`) compiles the core and shim into
`gmp-baccus-drm/1.0/libbaccus-drm.dylib` next to the bundled ClearKey
module, with the manifest alongside, and applies the same rpath, strip,
signing and permission steps. Registration with the GMP service is not
done yet: stock Gecko 162 only recognizes the manifest names
`WidevineCdm`, `clearkey` and `fake` as CDM plugin types
(`GMPParent::UpdatePluginType`), exposes no `app.kyrokageame.baccus.drm`
or ChinaDRM key system configuration in the EME layer, and discovers GMP
directories through the `MOZ_GMP_PATH` environment variable, which the
shell does not set. Until an engine patch adds the `baccus-drm` plugin
type and key system configurations and the shell points `MOZ_GMP_PATH`
at the bundled modules, the module is present in the IPA but not loaded
by Gecko.

## Tests

`scripts/drm_test.sh` builds and runs `scripts/drm_test.c` (published
vectors for AES, SHA-256, HMAC, CTR, CBC; cbcs pattern and subsample
behaviour; key wrap cross-checked against OpenSSL; license expiry,
tamper, revocation, policy, device binding and wrong-key rejection;
ClearKey parsing; PSSH parsing; registry negotiation; GMP session
flow for ClearKey and Baccus DRM) and then
cross-compiles the four core sources for every target triple the host
clang accepts. `scripts/drm_shim_test.sh` builds the shim as a host
shared library and drives it through `dlopen` with a mock CDM host:
export surface, bridge-only key system refusal, ClearKey session
roundtrip with JWK update and cenc/cbcs decrypt, Baccus DRM wrapped
license roundtrip with cbcs pattern and subsamples, provisioning absent
and tampered license rejection, and decrypt-only decoder refusal.
