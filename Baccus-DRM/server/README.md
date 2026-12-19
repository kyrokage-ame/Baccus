# Baccus DRM license server

Reference license server for the Baccus DRM key system
(`app.kyrokageame.baccus.drm`). Python 3 standard library only.

## Run

```
cp config.example.json config.json
python3 baccus_drm_server.py --config config.json --host 127.0.0.1 --port 8765
```

Replace every zero key in `config.json` before use. `issuer_key` signs
licenses (HMAC-SHA256), `device_kek` wraps content keys (AES Key Wrap,
RFC 3394), and `keys` maps each key ID to its content key. Set `token`
or the `BACCUS_DRM_TOKEN` environment variable to require
`Authorization: Bearer <token>` on license requests. Put the server
behind HTTPS in production.

## Endpoints

- `GET /health` returns `{"ok":true}`.
- `POST /license` accepts the CDM license request (`BDR1`, one count
  byte, then 16-byte key IDs) and returns one 156-byte wrapped license
  per requested key ID, concatenated. It also accepts JSON
  `{"kids":["<hex>", ...], "device_id":"<hex>"}`.
  `X-Baccus-Device-Id: <hex>` binds licenses to a device.

Unknown key IDs return 404, revoked key IDs 403.

## Packaging content

1. Pick a 16-byte key ID and content key per title or track.
2. Encrypt with CENC (AES-128-CTR) or CBCS (AES-128-CBC pattern) using
   that key, for example with GPAC (`MP4Box -crypt`) or Shaka Packager
   (`--protection_scheme cenc` / `cbcs`, `--keys` with the same key ID
   and key, `--pssh` carrying the Baccus DRM system ID from
   `src/baccus_drm.c`, `bacc005101e7a4b009d726d0100000001`).
3. Register the key ID and content key in `config.json`.
4. Serve the manifest and segments over HTTPS and point the player at
   this license endpoint. `examples/player.html` shows the EME side.

The content key never leaves the server in clear form: licenses carry
it wrapped under the device KEK and signed with the issuer key.
