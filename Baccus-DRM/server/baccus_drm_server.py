#!/usr/bin/env python3
import argparse
import hashlib
import hmac
import json
import os
import secrets
import struct
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

LICENSE_LEN = 156


def _gf_mul(a, b):
    result = 0
    while b:
        if b & 1:
            result ^= a
        a = ((a << 1) ^ (0x1B if a & 0x80 else 0)) & 0xFF
        b >>= 1
    return result


def _gf_pow(a, e):
    result = 1
    while e:
        if e & 1:
            result = _gf_mul(result, a)
        a = _gf_mul(a, a)
        e >>= 1
    return result


def _sbox():
    table = []
    for value in range(256):
        inverse = 0 if value == 0 else _gf_pow(value, 254)
        s = inverse
        for shift in (1, 2, 3, 4):
            s ^= ((inverse << shift) | (inverse >> (8 - shift))) & 0xFF
        table.append((s ^ 0x63) & 0xFF)
    return table


SBOX = _sbox()
RCON = [0x01, 0x02, 0x04, 0x08, 0x10, 0x20, 0x40, 0x80, 0x1B, 0x36]


def aes128_encrypt_block(key, block):
    if len(key) != 16 or len(block) != 16:
        raise ValueError("aes128 key and block must be 16 bytes")
    words = [list(key[i:i + 4]) for i in range(0, 16, 4)]
    for i in range(4, 44):
        temp = list(words[i - 1])
        if i % 4 == 0:
            temp = [SBOX[temp[1]] ^ RCON[i // 4 - 1], SBOX[temp[2]],
                    SBOX[temp[3]], SBOX[temp[0]]]
        words.append([words[i - 4][j] ^ temp[j] for j in range(4)])
    state = [block[i] ^ words[i // 4][i % 4] for i in range(16)]

    def sub_bytes():
        for i in range(16):
            state[i] = SBOX[state[i]]

    def shift_rows():
        old = list(state)
        for row in range(4):
            for col in range(4):
                state[col * 4 + row] = old[((col + row) % 4) * 4 + row]

    def mix_columns():
        for col in range(4):
            a = state[col * 4:col * 4 + 4]
            state[col * 4 + 0] = _gf_mul(a[0], 2) ^ _gf_mul(a[1], 3) ^ a[2] ^ a[3]
            state[col * 4 + 1] = a[0] ^ _gf_mul(a[1], 2) ^ _gf_mul(a[2], 3) ^ a[3]
            state[col * 4 + 2] = a[0] ^ a[1] ^ _gf_mul(a[2], 2) ^ _gf_mul(a[3], 3)
            state[col * 4 + 3] = _gf_mul(a[0], 3) ^ a[1] ^ a[2] ^ _gf_mul(a[3], 2)

    def add_round_key(round_index):
        for i in range(16):
            state[i] ^= words[round_index * 4 + i // 4][i % 4]

    for round_index in range(1, 10):
        sub_bytes()
        shift_rows()
        mix_columns()
        add_round_key(round_index)
    sub_bytes()
    shift_rows()
    add_round_key(10)
    return bytes(state)


def aes_key_wrap(kek, key):
    if len(key) != 16:
        raise ValueError("content key must be 16 bytes")
    a = 0xA6A6A6A6A6A6A6A6
    r = [key[0:8], key[8:16]]
    for j in range(6):
        for i in range(2):
            block = struct.pack(">Q", a) + r[i]
            encrypted = aes128_encrypt_block(kek, block)
            a = struct.unpack(">Q", encrypted[:8])[0] ^ (2 * j + i + 1)
            r[i] = encrypted[8:]
    return struct.pack(">Q", a) + r[0] + r[1]


class LicenseIssuer:
    def __init__(self, config):
        self.issuer_id = bytes.fromhex(config["issuer_id"])
        self.issuer_key = bytes.fromhex(config["issuer_key"])
        self.device_kek = bytes.fromhex(config["device_kek"])
        self.keys = {bytes.fromhex(kid): bytes.fromhex(key)
                     for kid, key in config["keys"].items()}
        self.policy = config.get("policy", {})
        self.revoked_kids = {bytes.fromhex(x)
                              for x in config.get("revoked_kids", [])}
        if len(self.issuer_id) != 16 or len(self.issuer_key) != 32:
            raise ValueError("issuer_id must be 16 bytes, issuer_key 32 bytes")
        if len(self.device_kek) != 16:
            raise ValueError("device_kek must be 16 bytes")
        for kid, key in self.keys.items():
            if len(kid) != 16 or len(key) != 16:
                raise ValueError("kid and content key must be 16 bytes")

    def issue(self, kid, device_id=b"\x00" * 16, now=None):
        if kid in self.revoked_kids:
            raise PermissionError("kid revoked")
        if kid not in self.keys:
            raise KeyError("unknown kid")
        if len(device_id) != 16:
            raise ValueError("device_id must be 16 bytes")
        now = int(time.time()) if now is None else int(now)
        ttl = int(self.policy.get("ttl_seconds", 86400))
        scheme = 2 if self.policy.get("scheme") == "cbcs" else 1
        flags = 0
        if self.policy.get("persistent"):
            flags |= 1
        if self.policy.get("offline"):
            flags |= 2
        if self.policy.get("hdcp_required"):
            flags |= 4
        if self.policy.get("output_protection"):
            flags |= 8
        header = struct.pack(
            ">4sBBH16s16s16s16sQQIII",
            b"BDL1", 1, scheme, 0, kid, secrets.token_bytes(16),
            self.issuer_id, device_id, now,
            0 if ttl == 0 else now + ttl, flags,
            int(self.policy.get("max_width", 0)),
            int(self.policy.get("max_height", 0)))
        body = header + aes_key_wrap(self.device_kek, self.keys[kid])
        signature = hmac.new(self.issuer_key, body, hashlib.sha256).digest()
        license_bytes = body + signature
        assert len(license_bytes) == LICENSE_LEN
        return license_bytes

    def issue_for_request(self, body, device_id=b"\x00" * 16):
        if len(body) < 5 or body[:4] != b"BDR1":
            raise ValueError("expected BDR1 license request")
        count = body[4]
        if count == 0 or len(body) != 5 + count * 16:
            raise ValueError("malformed BDR1 license request")
        return b"".join(
            self.issue(body[5 + i * 16:5 + (i + 1) * 16], device_id)
            for i in range(count))


def make_handler(issuer, token):
    class Handler(BaseHTTPRequestHandler):
        def log_message(self, fmt, *args):
            pass

        def _send(self, status, body, content_type="application/octet-stream"):
            self.send_response(status)
            self.send_header("Content-Type", content_type)
            self.send_header("Content-Length", str(len(body)))
            self.send_header("Access-Control-Allow-Origin", "*")
            self.send_header("Access-Control-Allow-Headers",
                             "Content-Type, Authorization, X-Baccus-Device-Id")
            self.end_headers()
            self.wfile.write(body)

        def do_OPTIONS(self):
            self._send(204, b"")

        def do_GET(self):
            if self.path == "/health":
                self._send(200, b'{"ok":true}', "application/json")
            else:
                self._send(404, b"not found", "text/plain")

        def do_POST(self):
            if self.path != "/license":
                self._send(404, b"not found", "text/plain")
                return
            if token and not hmac.compare_digest(
                    self.headers.get("Authorization", ""),
                    "Bearer " + token):
                self._send(401, b"unauthorized", "text/plain")
                return
            length = int(self.headers.get("Content-Length", "0"))
            if length <= 0 or length > 65536:
                self._send(400, b"bad length", "text/plain")
                return
            body = self.rfile.read(length)
            device_header = self.headers.get("X-Baccus-Device-Id", "")
            try:
                device_id = (bytes.fromhex(device_header)
                             if device_header else b"\x00" * 16)
                if body[:1] == b"{":
                    request = json.loads(body)
                    kids = [bytes.fromhex(kid) for kid in request["kids"]]
                    if request.get("device_id"):
                        device_id = bytes.fromhex(request["device_id"])
                    result = b"".join(issuer.issue(kid, device_id)
                                       for kid in kids)
                else:
                    result = issuer.issue_for_request(body, device_id)
            except PermissionError:
                self._send(403, b"revoked", "text/plain")
                return
            except KeyError:
                self._send(404, b"unknown kid", "text/plain")
                return
            except Exception as error:
                self._send(400, str(error).encode(), "text/plain")
                return
            self._send(200, result)

    return Handler


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--config", required=True)
    parser.add_argument("--host", default="127.0.0.1")
    parser.add_argument("--port", type=int, default=8765)
    args = parser.parse_args()
    with open(args.config, "r", encoding="utf-8") as handle:
        config = json.load(handle)
    issuer = LicenseIssuer(config)
    token = os.environ.get("BACCUS_DRM_TOKEN", config.get("token", ""))
    server = ThreadingHTTPServer((args.host, args.port),
                                 make_handler(issuer, token))
    print("baccus-drm license server on %s:%d" % (args.host, args.port))
    server.serve_forever()


if __name__ == "__main__":
    main()
