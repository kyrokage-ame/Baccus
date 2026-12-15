# Tor

[Top](../README-EN.md)

## Settings

- Location: basic settings (Privacy)
- Toggle: Tor ON/OFF, default OFF
- "JIT off" sits directly under Tor (default OFF, applies on restart), in the order Tor, JIT off, Tor status. Turning it on switches `javascript.options.disable_jit` and related prefs and runs on the sm-nojit no-JIT layer ([gecko.md](gecko.md))
- SOCKS5: 127.0.0.1:9050
- Control port: 127.0.0.1:9051 (Android/desktop)

## Status display

- iOS: only two states, "接続済み" (connected) and "未接続" (not connected).
- Android: "未接続", "接続中 %" (connecting), "接続済み", and "失敗" (failed).
- Desktop: "未接続", "接続中", "接続済み", and "失敗".

## Routing per platform

- Android: libtor.so and GeoIP data (geoip/geoip6) from tor-android 0.4.9.18.1 are bundled in the APK. Turning Tor on starts SOCKS5 on 127.0.0.1:9050 and points Gecko at it. Page traffic and DNS go through Tor and .onion opens. Pages opened before connection completes load automatically once connected, and traffic does not leak to direct connections while unconnected.
- Desktop: the Tor Project expert bundle 16.0.4 (Tor 0.4.9.18) is bundled per target (windows-aarch64 uses the x64 build; unverified on device). Pluggable transports are not bundled, so bridges are unavailable; direct connections only. Page traffic and DNS go through Tor.
- iOS: the Tor static library is linked into the original shell and turning Tor on starts SOCKS5 on 127.0.0.1:9050 in an app thread. Gecko proxy settings (`network.proxy.socks` etc., remote DNS on) route page traffic, DNS, and .onion through Tor. Native fetches such as extension downloads, RSS/news, and favicons also go through Tor. Real connection is not verified. License notices ship as `TorNotice.txt` in the app.

## Core and prefs

- `core/src/baccus_ext.c`: Tor state management, SOCKS5 greeting/CONNECT generation, bootstrap progress parsing, control command generation.
- `patches/gecko/0005-baccus-tor.patch`: SOCKS5 proxy, remote DNS, .onion allowed, fingerprinting resistance, first-party isolation, WebRTC off, geolocation off, disk cache off.

## Not verified

- Bootstrap completion, Tor-routed browsing, and .onion reachability on real devices and networks are not verified.
- In the verification environment, direct TLS to Tor relays was blocked and desktop bootstrap stopped at 10%, but no traffic leaked to direct connections.
