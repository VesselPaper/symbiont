"""靶场演示服务：页面右下角的「重置靶场环境」按钮调它。

除了重置，它还负责按需拉起演示站：七个演示站平时都是停的，
点进哪一关才启动哪一关，启动前先把别的演示站停掉，一台机器只跑一个。

只绑 127.0.0.1，不对外。跨源只放行靶场页面那两个地址。

    python scripts/range_control.py
    # 靶场页面 http://127.0.0.1:18080/attack/
"""
import json
import os
import pathlib
import re
import secrets
import subprocess
import threading
import time
import urllib.request
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import urlparse

ROOT = pathlib.Path(__file__).resolve().parent.parent

HOST, PORT = "127.0.0.1", 18082
ALLOWED_ORIGINS = {"http://127.0.0.1:18080", "http://localhost:18080"}
ALLOWED_HOSTS = {"127.0.0.1:18082", "localhost:18082"}
TOKEN_FILE = ROOT / "deploy" / "attack" / "control-token.json"
TOKEN = secrets.token_urlsafe(32)
JSON_HEADERS = {"Content-Type": "application/json; charset=utf-8"}

# 预检要说明允许哪些方法，浏览器才肯把后续请求发出来。
CORS_HEADERS = {
    "Access-Control-Allow-Methods": "POST, GET, OPTIONS",
    "Access-Control-Allow-Headers": "Content-Type, X-Control-Token",
    "Access-Control-Max-Age": "600",
}


def write_token() -> None:
    """把这一轮的控制令牌写到靶场静态目录。

    页面和控制在同一个静态站下，页面用同源 fetch 取；别的站点因为靶场站没有 CORS 头读不到。
    先写临时文件再 replace，避免页面正好读到半截 JSON。
    """
    TOKEN_FILE.parent.mkdir(parents=True, exist_ok=True)
    tmp = TOKEN_FILE.with_suffix(".tmp")
    tmp.write_text(json.dumps({"token": TOKEN}), encoding="utf-8")
    os.replace(tmp, TOKEN_FILE)


def run_reset(level: str = "") -> dict:
    """把靶场环境恢复到某一关的起点。

    为什么不在这里把重置动作重写一遍：按钮和「双击重置靶场.bat」必须是同一套动作，
    两处各写一份迟早对不上。脚本负责还原网关配置、按关打未修补丁、还原代码、重建靶标。

    level 为空表示只还原、不打补丁；页面会把当前页面对应的关卡 id 带上来。
    """
    args = ["powershell", "-NoProfile", "-ExecutionPolicy", "Bypass",
            "-File", str(ROOT / "scripts" / "range_reset.ps1")]
    if level:
        args += ["-Level", level]
    started = time.time()
    proc = subprocess.run(args, capture_output=True, text=True, encoding="utf-8",
                          errors="replace", cwd=str(ROOT), timeout=180)
    output = ((proc.stdout or "") + (proc.stderr or "")).strip()
    return {"ok": proc.returncode == 0, "level": level, "output": output[-1500:],
            "ms": int((time.time() - started) * 1000)}


SERVICES = {
    "csrf": "demo-csrf",
    "clickjack": "demo-clickjack",
    "xss": "demo-xss",
    "tamper": "demo-tamper",
    "guess-id": "demo-guessid",
    "noauth-write": "demo-noauth",
    "cors-read": "demo-cors",
}

# 七个演示站各自一个容器、一个回环端口。平时全是停的，点进哪一关才起哪一关。
DEMOS = {
    "csrf": {"service": "demo-csrf", "container": "range-demo-csrf", "port": 19001,
             "name": "跨站请求伪造"},
    "clickjack": {"service": "demo-clickjack", "container": "range-demo-clickjack", "port": 19002,
                  "name": "点击劫持"},
    "xss": {"service": "demo-xss", "container": "range-demo-xss", "port": 19003,
            "name": "存储型 XSS"},
    "tamper": {"service": "demo-tamper", "container": "range-demo-tamper", "port": 19004,
               "name": "报名状态篡改"},
    "guess-id": {"service": "demo-guessid", "container": "range-demo-guessid", "port": 19005,
                 "name": "猜测设备 id 读取报名"},
    "noauth-write": {"service": "demo-noauth", "container": "range-demo-noauth", "port": 19006,
                     "name": "无认证写报名"},
    "cors-read": {"service": "demo-cors", "container": "range-demo-cors", "port": 19007,
                  "name": "跨站读取"},
}

STATE_LOCK = threading.Lock()
# level -> {"phase": 检查中/停止中/启动中/就绪/失败, "error": ""}
DEMO_STATE: dict[str, dict] = {}
STARTING: set[str] = set()


def docker(args: list[str], timeout: int = 120) -> subprocess.CompletedProcess:
    return subprocess.run(["docker"] + args, capture_output=True, text=True,
                          encoding="utf-8", errors="replace", cwd=str(ROOT), timeout=timeout)


def running_demos() -> list[str]:
    """现在正在跑的演示站容器名，按名字排序。"""
    proc = docker(["ps", "--filter", "name=range-demo-", "--format", "{{.Names}}"], timeout=20)
    names = [line.strip() for line in (proc.stdout or "").splitlines() if line.strip().startswith("range-demo-")]
    return sorted(names)


def http_ok(url: str) -> bool:
    try:
        with urllib.request.urlopen(url, timeout=1.5) as resp:
            return 200 <= resp.status < 300
    except Exception:
        return False


def set_phase(level: str, phase: str, error: str = "") -> None:
    with STATE_LOCK:
        DEMO_STATE[level] = {"phase": phase, "error": error}


def demo_url(level: str) -> str:
    return f"http://127.0.0.1:{DEMOS[level]['port']}/"


def demo_is_current(level: str) -> bool:
    """现在跑着的就是这一关的演示站，而且能正常响应。"""
    info = DEMOS[level]
    return running_demos() == [info["container"]] and http_ok(demo_url(level) + "healthz")


def ensure_demo(level: str) -> None:
    """把这一关的演示站跑起来：已经是它就什么都不做，不是它就先停再起。

    先看当前在跑的是不是这一关，是就直接返回，省掉一次无谓的停止和重启。
    """
    info = DEMOS[level]
    with STATE_LOCK:
        if level in STARTING:
            return
        STARTING.add(level)
    try:
        set_phase(level, "检查中")
        current = running_demos()
        if current == [info["container"]] and http_ok(demo_url(level) + "healthz"):
            set_phase(level, "就绪")
            return
        if current:
            set_phase(level, "停止中")
            docker(["stop", "-t", "5"] + current, timeout=60)
            # 被停掉的演示站不可能是「就绪」，否则再点回来会误以为它还开着
            for other, other_info in DEMOS.items():
                if other != level and other_info["container"] in current:
                    set_phase(other, "未启动")
        set_phase(level, "启动中")
        proc = docker(["compose", "--env-file", "deploy/.env",
                       "-f", "deploy/range/docker-compose.yml", "--profile", "demo",
                       "up", "-d", "--no-deps", info["service"]], timeout=180)
        if proc.returncode != 0:
            set_phase(level, "失败", ((proc.stderr or "") + (proc.stdout or "")).strip()[-300:])
            return
        deadline = time.time() + 40
        while time.time() < deadline:
            if http_ok(demo_url(level) + "healthz"):
                set_phase(level, "就绪")
                return
            time.sleep(0.4)
        set_phase(level, "失败", "服务器 40 秒内没有起来")
    except Exception as exc:
        set_phase(level, "失败", f"{type(exc).__name__}: {exc}")
    finally:
        with STATE_LOCK:
            STARTING.discard(level)


LOADING_PAGE = """<!DOCTYPE html>
<html lang="zh-CN">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>正在启动演示环境</title>
<style>
  html, body {{ height:100%; margin:0; background:#0b0c0a; color:#cfd6e4;
    font:16px/1.8 "Microsoft YaHei","Segoe UI",system-ui,sans-serif; }}
  main {{ height:100%; display:flex; flex-direction:column;
    align-items:center; justify-content:center; gap:18px; }}
  .ring {{ width:46px; height:46px; border:3px solid #2a2e26; border-top-color:#7bd88f;
    border-radius:50%; animation:spin 900ms linear infinite; }}
  @keyframes spin {{ to {{ transform:rotate(360deg); }} }}
  h1 {{ margin:0; font:600 22px/1.4 Georgia,"Songti SC",serif; color:#e8ecf3; }}
  .status {{ margin:0; color:#8b9285; font-size:14px; min-height:22px; }}
  .error {{ color:#e07b6a; max-width:560px; text-align:center; }}
  a.retry {{ color:#7bd88f; }}
</style>
</head>
<body>
<main>
  <div class="ring" id="ring"></div>
  <h1>{name}</h1>
  <p class="status" id="status">正在检查运行中的演示站…</p>
</main>
<script>
(function () {{
  var phaseText = {{
    "检查中": "正在检查运行中的演示站…",
    "停止中": "正在停止上一个演示站…",
    "启动中": "正在启动本关的服务器…",
    "就绪": "已就绪，正在进入…",
    "失败": "启动失败"
  }};
  var statusEl = document.getElementById('status');
  var ring = document.getElementById('ring');
  var startedAt = Date.now();
  var timer = setInterval(poll, 500);

  function poll() {{
    fetch('/demo/{level}/status', {{ cache: 'no-store' }})
      .then(function (r) {{ return r.json(); }})
      .then(function (data) {{
        if (data.phase === '失败') {{
          clearInterval(timer);
          ring.style.animation = 'none';
          ring.style.borderTopColor = '#e07b6a';
          statusEl.className = 'status error';
          statusEl.textContent = data.error || '启动失败，回上一页重试';
          return;
        }}
        statusEl.textContent = phaseText[data.phase] || '正在启动…';
        if (data.phase === '就绪' && Date.now() - startedAt > 600) {{
          clearInterval(timer);
          location.replace(data.url);
        }}
      }})
      .catch(function () {{ statusEl.textContent = '等待控制服务响应…'; }});
  }}
  poll();
}})();
</script>
</body>
</html>"""


def loading_page(level: str) -> str:
    return LOADING_PAGE.format(level=level, name=DEMOS[level]["name"])


def stop_other_demos(keep: str) -> list[str]:
    """把其它演示站停掉，保证同一时间只开一个。

    演示是一关一关讲的，同时开多个会让人分不清哪个页面属于哪一关；
    而且 19001–19007 这些端口都摆在眼前，残留的站容易被误点。
    """
    stopped: list[str] = []
    for item in DEMOS.values():
        if item["service"] == keep:
            continue
        proc = subprocess.run(["docker", "stop", item["container"]],
                              capture_output=True, text=True, encoding="utf-8",
                              errors="replace", timeout=60)
        if proc.returncode == 0:
            stopped.append(item["container"])
    return stopped


def run_deploy(level: str) -> dict:
    """按改过的代码重新构建演示站镜像并部署，相当于一次「构建 + 发布」。"""
    service = SERVICES.get(level)
    if not service:
        return {"ok": False, "level": level, "error": "这个关卡没有对应的演示站"}
    args = ["docker", "compose", "--env-file", "deploy/.env",
            "-f", "deploy/range/docker-compose.yml", "--profile", "demo",
            "up", "-d", "--no-deps", "--build",
            # 演示站的代码是挂进容器的，镜像不变时 compose 不会重建容器，
            # 改过的 app.py 就一直跑不起来。这里强制重建，让「重新部署」真的生效。
            # 不带 demo profile 时，compose 会把带 profiles 的服务当成未启用，容器被停掉。
            "--force-recreate", service]
    started = time.time()
    proc = subprocess.run(args, capture_output=True, text=True, encoding="utf-8",
                          errors="replace", cwd=str(ROOT), timeout=300)
    output = ((proc.stdout or "") + (proc.stderr or "")).strip()
    stopped = stop_other_demos(service) if proc.returncode == 0 else []
    return {"ok": proc.returncode == 0, "level": level, "service": service,
            "output": output[-1500:], "stopped": stopped,
            "ms": int((time.time() - started) * 1000)}


class Handler(BaseHTTPRequestHandler):
    def _host_ok(self) -> bool:
        return self.headers.get("Host", "") in ALLOWED_HOSTS

    def _origin_ok(self) -> bool:
        origin = self.headers.get("Origin", "")
        # 命令行没有 Origin；浏览器一定有。有 Origin 就必须是靶场自己那两个地址。
        return not origin or origin in ALLOWED_ORIGINS

    def _token_ok(self) -> bool:
        return self.headers.get("X-Control-Token", "") == TOKEN

    def _read_json(self) -> dict:
        length = int(self.headers.get("Content-Length") or 0)
        if length <= 0:
            return {}
        try:
            data = json.loads(self.rfile.read(length).decode("utf-8"))
            return data if isinstance(data, dict) else {}
        except Exception:
            return {}

    def _cors(self) -> None:
        origin = self.headers.get("Origin", "")
        self.send_header("Vary", "Origin")
        if origin in ALLOWED_ORIGINS:
            self.send_header("Access-Control-Allow-Origin", origin)
            for key, value in CORS_HEADERS.items():
                self.send_header(key, value)
        # 不认识的来源不回 Access-Control-Allow-Origin。

    def _send(self, code: int, payload: dict) -> None:
        body = json.dumps(payload, ensure_ascii=False).encode("utf-8")
        self.send_response(code)
        self._cors()
        for k, v in JSON_HEADERS.items():
            self.send_header(k, v)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def _send_html(self, text: str) -> None:
        body = text.encode("utf-8")
        self.send_response(200)
        self._cors()
        self.send_header("Content-Type", "text/html; charset=utf-8")
        self.send_header("Cache-Control", "no-store")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def _deny(self) -> None:
        self._send(403, {"ok": False, "error": "forbidden"})

    def do_OPTIONS(self) -> None:
        if not self._host_ok() or not self._origin_ok():
            self._deny()
            return
        self.send_response(204)
        self._cors()
        self.send_header("Content-Length", "0")
        self.end_headers()

    def do_GET(self) -> None:
        if not self._host_ok():
            self._deny()
            return
        path = urlparse(self.path).path
        if path == "/status":
            self._send(200, {"ok": True})
            return
        # 打开演示页：先给一张加载页，页面自己轮询状态，起好了再跳过去
        m = re.fullmatch(r"/demo/([a-z0-9-]{1,32})", path)
        if m:
            level = m.group(1)
            if level not in DEMOS:
                self._send(404, {"ok": False, "error": "这个关卡没有演示站"})
                return
            self._send_html(loading_page(level))
            return
        # 轮询状态：第一次调用就把启动任务挂到后台，避免请求一直卡着
        m = re.fullmatch(r"/demo/([a-z0-9-]{1,32})/status", path)
        if m:
            level = m.group(1)
            if level not in DEMOS:
                self._send(404, {"ok": False, "error": "这个关卡没有演示站"})
                return
            with STATE_LOCK:
                state = dict(DEMO_STATE.get(level) or {"phase": "检查中", "error": ""})
            # 记着「就绪」不等于现在真就绪：可能刚被别的关停掉了，这里每次核实一遍
            if state["phase"] == "就绪" and not demo_is_current(level):
                with STATE_LOCK:
                    DEMO_STATE[level] = {"phase": "检查中", "error": ""}
                state = {"phase": "检查中", "error": ""}
            if state["phase"] == "失败":
                # 重新打开页面就再试一次，失败状态不粘住
                with STATE_LOCK:
                    DEMO_STATE[level] = {"phase": "检查中", "error": ""}
                state = {"phase": "检查中", "error": ""}
            with STATE_LOCK:
                need_start = state["phase"] != "就绪" and level not in STARTING
            if need_start:
                threading.Thread(target=ensure_demo, args=(level,), daemon=True).start()
            state["url"] = demo_url(level)
            self._send(200, state)
            return
        self._send(404, {"ok": False, "error": "not found"})

    def do_POST(self) -> None:
        if not self._host_ok() or not self._origin_ok() or not self._token_ok():
            self._deny()
            return
        path = urlparse(self.path).path
        try:
            if path == "/deploy":
                level = str(self._read_json().get("level", "")).strip()
                if not re.fullmatch(r"[a-z0-9-]{1,32}", level or ""):
                    self._send(400, {"ok": False, "error": "关卡 id 不合法"})
                    return
                result = run_deploy(level)
                self._send(200 if result["ok"] else 500, result)
                return
            if path == "/reset":
                level = str(self._read_json().get("level", "")).strip()
                # 关卡 id 会拼进文件路径，只接受小写字母、数字和连字符
                if level and not re.fullmatch(r"[a-z0-9-]{1,32}", level):
                    self._send(400, {"ok": False, "error": "关卡 id 不合法"})
                    return
                result = run_reset(level)
                self._send(200 if result["ok"] else 500, result)
                return
            self._send(404, {"ok": False, "error": "not found"})
        except Exception as exc:  # 演示服务不能因为一次调用崩掉就整个断
            self._send(500, {"ok": False, "error": f"{type(exc).__name__}: {exc}"})

    def log_message(self, fmt, *args):  # 默认每个请求打一行，演示时刷屏
        pass


if __name__ == "__main__":
    write_token()
    print(f"演示服务在 http://{HOST}:{PORT}", flush=True)
    print(f"控制令牌写在 {TOKEN_FILE.relative_to(ROOT)}，只给同源页面读", flush=True)
    ThreadingHTTPServer((HOST, PORT), Handler).serve_forever()
