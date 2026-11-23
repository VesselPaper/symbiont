"""请求走私这一关的「旧版链路」。

前端代理：手写的旧代理实现，只按 Content-Length 算一条请求到哪结束，
却把收到的整块字节原样往后送（真实事故里常见）。
后端：Python 标准库 http.server，按 Content-Length 读正文、忽略 Transfer-Encoding，
后面的字节由它自己当成下一条请求继续解析——这是真实旧服务器的行为。

端口：
    8080  旧版代理（攻击者打这里）
    8081  旧版后端
    8082  记录接口（返回两层各自解析到的请求行）
"""

from __future__ import annotations

import json
import socket
import threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

PARSED: list[str] = []
LOCK = threading.Lock()


def record(who: str, line: str) -> None:
    with LOCK:
        PARSED.append(f"{who}: {line.strip()}")


def recv_all(conn: socket.socket) -> bytes:
    conn.settimeout(0.4)
    buf = b""
    while True:
        try:
            chunk = conn.recv(65536)
        except socket.timeout:
            break
        if not chunk:
            break
        buf += chunk
    return buf


def split_head(raw: bytes) -> tuple[bytes, bytes]:
    head, _, rest = raw.partition(b"\r\n\r\n")
    return head, rest


def content_length(head: bytes) -> int:
    for line in head.decode("latin-1").split("\r\n"):
        if line.lower().startswith("content-length:"):
            try:
                return int(line.split(":", 1)[1].strip())
            except ValueError:
                return 0
    return 0


def proxy_serve() -> None:
    server = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
    server.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    server.bind(("0.0.0.0", 8080))
    server.listen(16)
    while True:
        conn, _ = server.accept()
        raw = recv_all(conn)
        if not raw:
            conn.close()
            continue
        head, rest = split_head(raw)
        record("PROXY", head.split(b"\r\n", 1)[0].decode("latin-1"))
        upstream = socket.create_connection(("127.0.0.1", 8081), timeout=5)
        upstream.sendall(head + b"\r\n\r\n" + rest)
        answer = b""
        try:
            answer = upstream.recv(65536)
        except Exception:
            pass
        upstream.close()
        conn.sendall(answer or b"HTTP/1.1 200 OK\r\nContent-Length: 2\r\n\r\nok")
        conn.close()


class LegacyBackend(BaseHTTPRequestHandler):
    """标准库实现：按 Content-Length 读正文，把正文里剩下的字节当新请求继续解析。"""

    protocol_version = "HTTP/1.1"

    def _handle(self) -> None:
        length = int(self.headers.get("Content-Length") or 0)
        body = self.rfile.read(length) if length else b""
        record("BACKEND", self.requestline)
        # 正文里如果还藏着一条请求行，旧服务器会接着把它当请求处理
        for line in body.split(b"\r\n"):
            text = line.strip()
            if text.startswith((b"GET ", b"POST ", b"DELETE ", b"PUT ")):
                record("BACKEND", text.decode("latin-1"))
        payload = f"backend saw {self.requestline}".encode()
        self.send_response(200)
        self.send_header("Content-Type", "text/plain")
        self.send_header("Content-Length", str(len(payload)))
        self.end_headers()
        self.wfile.write(payload)

    do_GET = _handle
    do_POST = _handle
    do_DELETE = _handle
    do_PUT = _handle

    def log_message(self, *args):
        pass


class LogHandler(BaseHTTPRequestHandler):
    def do_GET(self):
        with LOCK:
            payload = json.dumps(PARSED, ensure_ascii=False, indent=2).encode()
        self.send_response(200)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(payload)))
        self.end_headers()
        self.wfile.write(payload)

    def log_message(self, *args):
        pass


def serve(port: int, handler) -> None:
    ThreadingHTTPServer(("0.0.0.0", port), handler).serve_forever()


if __name__ == "__main__":
    threading.Thread(target=serve, args=(8081, LegacyBackend), daemon=True).start()
    threading.Thread(target=serve, args=(8082, LogHandler), daemon=True).start()
    proxy_serve()
