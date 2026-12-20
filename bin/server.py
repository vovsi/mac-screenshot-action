#!/usr/bin/env python3
"""Tiny HTTP trigger: GET /shot?token=... returns a screenshot as JPEG."""
import hmac
import os
import subprocess
import tempfile
import threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import parse_qs, urlparse

HERE = Path(__file__).resolve().parent
SCRIPT = HERE / "mac-shot.sh"
TOKEN_FILE = Path.home() / ".config" / "macshot" / "token"
PORT = int(os.environ.get("MACSHOT_PORT", "8799"))
TOKEN = TOKEN_FILE.read_text().strip()
LOCK = threading.Lock()


class Handler(BaseHTTPRequestHandler):
    def _reply(self, code: int, text: str) -> None:
        body = (text + "\n").encode()
        self.send_response(code)
        self.send_header("Content-Type", "text/plain; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, fmt: str, *args) -> None:
        # never write the token to the log
        super().log_message("%s", f"{self.command} {urlparse(self.path).path} -> {args[1] if len(args) > 1 else ''} [{self.headers.get('User-Agent', '-')}]")

    def do_GET(self) -> None:
        url = urlparse(self.path)
        if url.path != "/shot":
            return self._reply(404, "not found")
        query = parse_qs(url.query)
        token = query.get("token", [""])[0]
        if not hmac.compare_digest(token, TOKEN):
            return self._reply(401, "unauthorized")
        if not LOCK.acquire(blocking=False):
            return self._reply(409, "busy")
        try:
            with tempfile.TemporaryDirectory() as tmp:
                out = Path(tmp) / "shot.jpg"
                env = dict(os.environ)
                size = query.get("size", [""])[0]
                if size.isdigit() and 100 <= int(size) <= 4000:
                    env["MACSHOT_MAX_SIDE"] = size
                res = subprocess.run([str(SCRIPT), str(out)], capture_output=True, text=True, timeout=120, env=env)
                image = out.read_bytes() if out.exists() else b""
        finally:
            LOCK.release()
        if res.returncode != 0 or not image:
            return self._reply(500, "error: " + (res.stderr.strip() or res.stdout.strip()))
        self.send_response(200)
        self.send_header("Content-Type", "image/jpeg")
        self.send_header("Content-Length", str(len(image)))
        self.end_headers()
        self.wfile.write(image)


if __name__ == "__main__":
    ThreadingHTTPServer(("0.0.0.0", PORT), Handler).serve_forever()
