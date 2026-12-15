#!/usr/bin/env python3
import hashlib
import os
import ssl
import sys
import subprocess
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

CACHE = os.environ.get(
    "BACCUS_MAVEN_CACHE",
    os.path.expanduser("~/workspace/iphone7-browser/engine-src/maven-mirror-cache"),
)
PORT = int(os.environ.get("BACCUS_MAVEN_PORT", "18080"))


class Handler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def log_message(self, fmt, *args):
        sys.stderr.write("%s %s\n" % (self.command, self.path))

    def do_HEAD(self):
        self.handle_req(head=True)

    def do_GET(self):
        self.handle_req(head=False)

    def handle_req(self, head):
        path = self.path.lstrip("/")
        if "/" not in path:
            self.send_error(404)
            return
        host, rest = path.split("/", 1)
        url = "https://%s/%s" % (host, rest)
        key = hashlib.sha256(url.encode()).hexdigest()
        cache_file = os.path.join(CACHE, host, key)
        meta_file = cache_file + ".meta"
        if os.path.exists(cache_file) and os.path.exists(meta_file):
            with open(meta_file, "rb") as f:
                status, ctype = f.read().decode().split("\n", 1)
            with open(cache_file, "rb") as f:
                data = f.read()
            self.reply(int(status), ctype, data, head)
            return
        data = None
        status = None
        ctype = "application/octet-stream"
        last_err = None
        for _ in range(4):
            try:
                proc = subprocess.run(
                    ["curl", "-sS", "-L", "--max-time", "45",
                     "-A", "Gradle/9.9.1",
                     "-w", "\n__BACCUS__%{http_code} %{content_type}",
                     url],
                    capture_output=True, timeout=60)
                out = proc.stdout
                marker = out.rfind(b"\n__BACCUS__")
                if proc.returncode != 0 or marker < 0:
                    last_err = proc.stderr.decode(errors="replace")[:200]
                    continue
                data = out[:marker]
                tail = out[marker + 11:].decode(errors="replace").strip()
                code, _, ct = tail.partition(" ")
                status = int(code)
                ctype = ct or "application/octet-stream"
                break
            except Exception as e:
                last_err = e
        if data is None:
            self.send_error(502, str(last_err))
            return
        os.makedirs(os.path.dirname(cache_file), exist_ok=True)
        tmp = cache_file + ".tmp%d.%d" % (os.getpid(), id(self))
        with open(tmp, "wb") as f:
            f.write(data)
        os.replace(tmp, cache_file)
        with open(meta_file, "w") as f:
            f.write("%d\n%s" % (status, ctype))
        self.reply(status, ctype, data, head)

    def reply(self, status, ctype, data, head):
        self.send_response(status)
        self.send_header("Content-Type", ctype)
        self.send_header("Content-Length", str(len(data)))
        self.send_header("Connection", "close")
        self.end_headers()
        self.close_connection = True
        if not head:
            try:
                self.wfile.write(data)
            except (BrokenPipeError, ConnectionResetError):
                pass


if __name__ == "__main__":
    os.makedirs(CACHE, exist_ok=True)
    ThreadingHTTPServer(("127.0.0.1", PORT), Handler).serve_forever()
