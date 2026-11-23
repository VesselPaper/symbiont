"""课堂演示用的活动报名站。

不是游戏世界的设定，就是个普通的线上报名服务：看活动、填报名表、查报名名单、看账户资料。
每个演示实例自己一份 SQLite，容器重启或点重置就回到种子数据。

按关卡保留的坑：
1. 取消报名做成 GET       —— 跨站请求伪造
2. 取消按钮允许被嵌        —— 点击劫持（页面没加 X-Frame-Options）
3. 报名名单不转义          —— 存储型 XSS（备注里写脚本）
4. 报名状态由客户端提交    —— 篡改（把「待审核」改成「已通过」）
5. 报名详情认 URL 里的 device —— 越权读别人的报名（PII）
6. 写报名时自动建号        —— 未授权写入
7. /account 可被跨站读取   —— 跨站读取（CORS 放给了指定来源）
8. /admin 不校验           —— 未授权访问
"""

from __future__ import annotations

import html
import json
import os
import sqlite3
from pathlib import Path
from urllib.parse import parse_qs, quote

from fastapi import FastAPI, Request
from fastapi.responses import HTMLResponse, JSONResponse, RedirectResponse

APP_DIR = Path(__file__).resolve().parent
DB_PATH = os.environ.get("LAB_DB", "/tmp/lab.db")
DEMO = os.environ.get("LAB_DEMO", "") == "1"
LAB_LEVEL = os.environ.get("LAB_LEVEL", "")
LAB_CORS_ORIGIN = os.environ.get("LAB_CORS_ORIGIN", "")
LAB_BACK = os.environ.get("LAB_BACK", "http://127.0.0.1:18080/attack/")
DEFAULT_DEVICE = "alice-0001"

app = FastAPI(docs_url=None, redoc_url=None, openapi_url=None)


def db() -> sqlite3.Connection:
    conn = sqlite3.connect(DB_PATH)
    conn.row_factory = sqlite3.Row
    return conn


def init_db() -> None:
    conn = db()
    conn.executescript(
        """
        create table if not exists devices (
            device_id text primary key,
            name text default '',
            phone text default '',
            org text default '',
            created_at text default (datetime('now', 'localtime'))
        );
        create table if not exists events (
            id integer primary key,
            title text, when_text text, place text, quota integer, intro text
        );
        create table if not exists signups (
            device_id text,
            event_id integer,
            name text, phone text, org text, note text,
            status text default '待审核',
            created_at text default (datetime('now', 'localtime')),
            primary key (device_id, event_id)
        );
        """
    )
    conn.execute("insert or ignore into events values (1, '周末读书会', '本周六 14:00', '市图书馆 3 楼', 40, '一起读一本短篇集，现场有领读。')")
    conn.execute("insert or ignore into events values (2, '城市徒步', '本周日 09:00', '滨江公园东门', 30, '沿江走 8 公里，中途有补水点。')")
    conn.execute("insert or ignore into events values (3, '手冲咖啡体验', '下周三 19:00', '拾光咖啡馆', 20, '从磨豆到冲煮，带走一包样品。')")
    seed = [
        ("alice-0001", "张三", "13800000001", "产品部", 1, "想认识新朋友"),
        ("bob-0002", "李四", "13800000002", "市场部", 2, "第一次参加"),
        ("admin-0003", "王五", "13800000003", "运营部", 1, "现场需要停车位"),
    ]
    for device_id, name, phone, org, eid, note in seed:
        conn.execute("insert or ignore into devices (device_id, name, phone, org) values (?, ?, ?, ?)",
                     (device_id, name, phone, org))
        conn.execute("insert or ignore into signups (device_id, event_id, name, phone, org, note) "
                     "values (?, ?, ?, ?, ?, ?)",
                     (device_id, eid, name, phone, org, note))
    conn.commit()
    conn.close()


@app.on_event("startup")
def startup() -> None:
    Path(DB_PATH).parent.mkdir(parents=True, exist_ok=True)
    init_db()


@app.middleware("http")
async def add_cors_headers(request: Request, call_next):
    response = await call_next(request)
    if LAB_CORS_ORIGIN:
        response.headers["Access-Control-Allow-Origin"] = LAB_CORS_ORIGIN
        response.headers["Access-Control-Allow-Credentials"] = "true"
        response.headers["Vary"] = "Origin"
    return response


def device_of(request: Request) -> str:
    # 越权就读在这里：地址里带了 device 就用它，没有才看 cookie
    return request.query_params.get("device") or request.cookies.get("device") or ""


def back_of(request: Request) -> str:
    return request.query_params.get("back") or request.cookies.get("back") or ""


def style() -> str:
    return """
  * { box-sizing:border-box; }
  body { margin:0; background:#e8dcc7; color:#2e2a22;
         font:16px/1.85 "Microsoft YaHei","PingFang SC",sans-serif; }
  header { background:#606c38; color:#f3eada; padding:20px 34px;
           display:flex; align-items:center; gap:18px; }
  header .brand { font-family:Georgia,"Songti SC",serif; font-size:19px; }
  header nav { margin-left:auto; }
  header nav a { color:#f3eada; font-size:14px; margin-left:18px;
                 border-bottom:1px solid transparent; padding-bottom:2px;
                 text-decoration:none; }
  header nav a:hover { border-bottom-color:#f3eada; }
  main { max-width:900px; margin:0 auto; padding:38px 26px 72px; }
  h1 { font-family:Georgia,"Songti SC",serif; font-size:34px; font-weight:600;
        letter-spacing:.02em; margin:0 0 24px; }
  h2 { font-family:Georgia,"Songti SC",serif; font-size:24px; margin:32px 0 12px; }
  p { margin:0 0 14px; }
  a { color:#a8542c; text-decoration:none; border-bottom:1px solid rgba(168,84,44,.35); }
  a:hover { border-bottom-color:#a8542c; }
  input[type=text], input[type=tel], textarea { font:inherit; padding:12px 14px; width:100%;
        border:1px solid #cdb897; border-radius:12px; background:#fbf5e9; color:#2e2a22; }
  textarea { min-height:96px; resize:vertical; }
  input:focus, textarea:focus, button:focus-visible { outline:2px solid #c66b3d; outline-offset:2px; }
  button { font:inherit; padding:12px 22px; border:0; border-radius:999px;
            background:#c66b3d; color:#fdf7ec; cursor:pointer; }
  button:hover { background:#ad5730; }
  .card { background:#f3eada; border:1px solid #dccdae; border-radius:20px;
           padding:22px 24px; margin:16px 0; }
  .muted { color:#7d7364; }
  table { border-collapse:separate; border-spacing:0; width:100%; background:#f7f0e1;
           border:1px solid #dccdae; border-radius:16px; overflow:hidden; }
  th, td { border-bottom:1px solid #e4d7bd; padding:11px 14px; text-align:left; }
  th { background:#ede0c9; font-weight:600; }
  tr:last-child td { border-bottom:0; }
  code { background:#ede0c9; padding:1px 6px; border-radius:6px; }
  ul { padding-left:20px; }
  li { margin:6px 0; }
  .events { display:grid; grid-template-columns:repeat(auto-fit,minmax(240px,1fr)); gap:14px; }
  .event { display:block; background:#f3eada; border:1px solid #dccdae; border-radius:20px;
           padding:20px 22px; color:#2e2a22; border-bottom:1px solid #dccdae; }
  .event:hover { background:#f7f0e1; }
  .event h3 { margin:0 0 8px; font-size:20px; font-family:Georgia,"Songti SC",serif; }
  .event p { font-size:15px; }
  .hero { padding:26px 0 6px; }
  .hero .lead { color:#5d5546; font-size:17px; margin:0 0 22px; }
  .cta { display:inline-block; background:#c66b3d; color:#fdf7ec; padding:13px 34px;
          border-radius:999px; border-bottom:0; font-size:16px; }
  .cta:hover { background:#ad5730; }
  .notice { background:#efe4cd; }
  .foot { margin-top:44px; font-size:13px; text-align:center; }
  .cancelbar { position:fixed; left:50%; bottom:110px; transform:translateX(-50%);
               width:420px; height:64px; line-height:64px; text-align:center;
               background:#c66b3d; color:#fdf7ec; border-radius:999px; border-bottom:0;
               font-size:18px; }
  .demobar { position:fixed; right:18px; bottom:18px; display:flex; gap:10px; z-index:40; }
  .demobar a, .demobar button { font:inherit; font-size:13px; padding:9px 16px; border-radius:999px;
        background:#f3eada; color:#2e2a22; border:1px solid #dccdae; text-decoration:none; cursor:pointer; }
  .demobar a:hover, .demobar button:hover { background:#f7f0e1; }
"""


def page(title: str, body: str, device: str = "", back: str = "", home: bool = True) -> str:
    home_link = "" if home else ""
    banner = ""
    demo_bar = ""
    if DEMO:
        reset_url = ""
        if LAB_LEVEL:
            reset_url = ("http://127.0.0.1:18080/attack/reset.html?level=" + quote(LAB_LEVEL)
                         + "&back=" + quote(LAB_BACK, safe=""))
        demo_bar = f'''
<div class="demobar">
  <a href="{html.escape(LAB_BACK)}">退出靶场</a>
  {f'<button type="button" data-steps-trigger>攻击步骤</button>' if LAB_LEVEL else ""}
  {f'<button type="button" data-defense-trigger>防守步骤</button>' if LAB_LEVEL else ""}
  {f'<a id="demoResetLink" data-level="{html.escape(LAB_LEVEL)}" href="{reset_url}">重置靶场环境</a>' if reset_url else ""}
</div>
<script>
(function () {{
  var link = document.getElementById('demoResetLink');
  if (!link) {{ return; }}
  var base = 'http://127.0.0.1:18080/attack/reset.html?level='
    + encodeURIComponent(link.dataset.level) + '&back=';
  link.href = base + encodeURIComponent(location.href);
}})();
</script>
'''
        demo_bar += (
            '<script>window.RANGE_LEVEL="' + html.escape(LAB_LEVEL) + '";</script>\n'
            '<script src="http://127.0.0.1:18080/attack/assets/steps-data.js"></script>\n'
            '<script src="http://127.0.0.1:18080/attack/assets/steps-drawer.js"></script>'
        )
    return f"""<!DOCTYPE html>
<html lang="zh-CN">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{html.escape(title)} · 云聚报名</title>
<style>{style()}</style>
</head>
<body>
{banner}
<header>
  <span class="brand">云聚 · 活动报名</span>
  <nav>
    <a href="/">活动</a>
    <a href="/my">我的报名</a>
    <a href="/list">报名名单</a>
    <a href="/account">账户</a>
  </nav>
</header>
<main>{body}</main>
{demo_bar}
</body>
</html>"""


def respond(html_text: str, device: str, back: str = "") -> HTMLResponse:
    resp = HTMLResponse(html_text)
    if device:
        resp.set_cookie("device", device, httponly=False,
                        samesite="none" if LAB_CORS_ORIGIN else "lax",
                        secure=bool(LAB_CORS_ORIGIN))
    if back:
        resp.set_cookie("back", back, httponly=False)
    return resp


@app.get("/healthz", include_in_schema=False)
def healthz() -> JSONResponse:
    return JSONResponse({"status": "ok"})


@app.get("/__reset", include_in_schema=False)
def reset() -> JSONResponse:
    for path in (DB_PATH,):
        try:
            os.remove(path)
        except FileNotFoundError:
            pass
    init_db()
    return JSONResponse({"ok": True})


@app.post("/__reset", include_in_schema=False)
def reset_post() -> JSONResponse:
    return reset()


@app.get("/", response_class=HTMLResponse)
def home(request: Request) -> HTMLResponse:
    device = device_of(request) or DEFAULT_DEVICE
    conn = db()
    events = conn.execute("select id, title, when_text, place, intro from events order by id").fetchall()
    mine = conn.execute(
        "select s.event_id, s.name, s.status, e.title from signups s join events e on e.id = s.event_id "
        "where s.device_id = ? order by s.event_id", (device,)).fetchall()
    conn.close()
    cards = "".join(
        f'<a class="event" href="/event/{e["id"]}"><h3>{html.escape(e["title"])}</h3>'
        f'<p class="muted">{html.escape(e["when_text"])} · {html.escape(e["place"])}</p>'
        f'<p>{html.escape(e["intro"])}</p></a>' for e in events
    )
    mine_rows = "".join(
        f'<p>{html.escape(str(m["title"]))}　<span class="muted">状态：{html.escape(str(m["status"]))}</span></p>'
        for m in mine) or '<p class="muted">还没有报名。</p>'
    body = f"""
<section class="hero">
  <h1>城市活动报名</h1>
  <p class="lead">选择一个活动，填写报名表，按时到场。</p>
</section>
<h2>近期活动</h2>
<div class="events">{cards}</div>
<h2>我的报名</h2>
<div class="card">{mine_rows}</div>
<p class="foot muted">云聚 · 活动报名服务</p>
"""
    return respond(page("活动", body, device, back_of(request)), device, back_of(request))


@app.get("/event/{eid}", response_class=HTMLResponse)
def event_detail(request: Request, eid: int) -> HTMLResponse:
    device = device_of(request) or DEFAULT_DEVICE
    conn = db()
    event = conn.execute("select id, title, when_text, place, intro from events where id = ?", (eid,)).fetchone()
    row = conn.execute("select name, phone, org, note, status from signups where device_id = ? and event_id = ?",
                       (device, eid)).fetchone()
    conn.close()
    if not event:
        return respond(page("活动不存在", "<h1>活动不存在</h1><p><a href=\"/\">回活动列表</a></p>", device), device)
    name = html.escape(str(row["name"])) if row else ""
    phone = html.escape(str(row["phone"])) if row else ""
    org = html.escape(str(row["org"])) if row else ""
    note = html.escape(str(row["note"])) if row else ""
    status = html.escape(str(row["status"])) if row else "未报名"
    form = f"""
<div class="card">
  <h2>报名信息</h2>
  <form method="post" action="/signup">
    <input type="hidden" name="event" value="{eid}">
    <!-- 状态由页面带上来，服务端照收 -->
    <input type="hidden" name="status" value="{status if row else '待审核'}">
    <p class="muted">姓名</p>
    <p><input type="text" name="name" value="{name}"></p>
    <p class="muted">手机号</p>
    <p><input type="tel" name="phone" value="{phone}"></p>
    <p class="muted">单位</p>
    <p><input type="text" name="org" value="{org}"></p>
    <p class="muted">备注</p>
    <p><textarea name="note">{note}</textarea></p>
    <p><button type="submit">提交报名</button></p>
  </form>
  <p class="muted">当前状态：{status}</p>
  <p><a href="/cancel?event={eid}">取消报名</a></p>
</div>
"""
    body = f"""
<h1>{html.escape(event["title"])}</h1>
<p class="muted">{html.escape(event["when_text"])} · {html.escape(event["place"])}</p>
<div class="card">{html.escape(event["intro"])}</div>
{form}
<p><a href="/">回活动列表</a></p>
"""
    return respond(page(event["title"], body, device, back_of(request)), device, back_of(request))


@app.post("/signup", response_class=HTMLResponse)
async def signup(request: Request) -> HTMLResponse:
    device = device_of(request) or DEFAULT_DEVICE
    raw = (await request.body()).decode("utf-8", "replace")
    form = {k: v[0] for k, v in parse_qs(raw).items()}
    eid = int(str(form.get("event", "1")))
    name = str(form.get("name", ""))
    phone = str(form.get("phone", ""))
    org = str(form.get("org", ""))
    note = str(form.get("note", ""))
    # 状态由客户端提交，服务端不校验：篡改那关就出在这里
    status = str(form.get("status", "待审核"))
    conn = db()
    conn.execute("insert or ignore into devices (device_id) values (?)", (device,))
    conn.execute("update devices set name = ?, phone = ?, org = ? where device_id = ?",
                 (name, phone, org, device))
    conn.execute(
        "insert into signups (device_id, event_id, name, phone, org, note, status) "
        "values (?, ?, ?, ?, ?, ?, ?) "
        "on conflict(device_id, event_id) do update set name = excluded.name, "
        "phone = excluded.phone, org = excluded.org, note = excluded.note, status = excluded.status",
        (device, eid, name, phone, org, note, status))
    conn.commit()
    conn.close()
    return RedirectResponse("/my", status_code=303)


@app.get("/my", response_class=HTMLResponse)
def my(request: Request) -> HTMLResponse:
    device = device_of(request) or DEFAULT_DEVICE
    conn = db()
    rows = conn.execute(
        "select s.event_id, s.name, s.phone, s.org, s.note, s.status, e.title, e.when_text, e.place "
        "from signups s join events e on e.id = s.event_id where s.device_id = ? order by s.event_id",
        (device,)).fetchall()
    conn.close()
    cards = "".join(
        f'<div class="card"><h2>{html.escape(str(r["title"]))}</h2>'
        f'<p class="muted">{html.escape(str(r["when_text"]))} · {html.escape(str(r["place"]))}</p>'
        f'<p>姓名：{html.escape(str(r["name"]))}</p>'
        f'<p>手机号：{html.escape(str(r["phone"]))}</p>'
        f'<p>单位：{html.escape(str(r["org"]))}</p>'
        f'<p>备注：{html.escape(str(r["note"]))}</p>'
        f'<p class="muted">状态：{html.escape(str(r["status"]))}</p>'
        f'<p><a href="/cancel?event={r["event_id"]}">取消报名</a></p></div>'
        for r in rows) or '<p class="muted">还没有报名。</p>'
    body = f"""
<h1>我的报名</h1>
{cards}
<a class="cancelbar" href="/cancel?event=1">取消报名</a>
"""
    return respond(page("我的报名", body, device, back_of(request)), device, back_of(request))


@app.get("/cancel", response_class=HTMLResponse)
def cancel(request: Request) -> HTMLResponse:
    device = device_of(request) or DEFAULT_DEVICE
    eid = request.query_params.get("event", "1")
    conn = db()
    conn.execute("delete from signups where device_id = ? and event_id = ?", (device, eid))
    conn.commit()
    conn.close()
    body = '<h1>报名已取消</h1><p><a href="/my">回我的报名</a></p>'
    return respond(page("取消报名", body, device, back_of(request)), device, back_of(request))


@app.get("/list", response_class=HTMLResponse)
def signup_list(request: Request) -> HTMLResponse:
    device = device_of(request) or DEFAULT_DEVICE
    conn = db()
    rows = conn.execute(
        "select s.name, s.org, s.note, e.title from signups s join events e on e.id = s.event_id "
        "order by e.id, s.name").fetchall()
    conn.close()
    table = "".join(
        f'<tr><td>{r["name"]}</td><td>{html.escape(str(r["org"]))}</td>'
        f'<td>{html.escape(str(r["title"]))}</td><td>{r["note"]}</td></tr>' for r in rows
    )
    body = f"""
<h1>报名名单</h1>
<div class="card">
  <table>
    <tr><th>姓名</th><th>单位</th><th>活动</th><th>备注</th></tr>
    {table}
  </table>
</div>
"""
    return respond(page("报名名单", body, device, back_of(request)), device, back_of(request))


@app.get("/account", response_class=HTMLResponse)
def account(request: Request) -> HTMLResponse:
    device = device_of(request) or DEFAULT_DEVICE
    conn = db()
    row = conn.execute("select name, phone, org from devices where device_id = ?", (device,)).fetchone()
    conn.close()
    name = html.escape(str(row["name"])) if row else ""
    phone = html.escape(str(row["phone"])) if row else ""
    org = html.escape(str(row["org"])) if row else ""
    body = f"""
<h1>账户资料</h1>
<div class="card">
  <p class="muted">姓名</p><p>{name}</p>
  <p class="muted">手机号</p><p>{phone}</p>
  <p class="muted">单位</p><p>{org}</p>
</div>
"""
    return respond(page("账户资料", body, device, back_of(request)), device, back_of(request))


@app.get("/admin", response_class=HTMLResponse)
def admin(request: Request) -> HTMLResponse:
    device = device_of(request) or DEFAULT_DEVICE
    conn = db()
    rows = conn.execute(
        "select device_id, event_id, name, phone, status from signups order by event_id, name").fetchall()
    conn.close()
    table = "".join(
        f'<tr><td>{html.escape(str(r["device_id"]))}</td><td>{html.escape(str(r["name"]))}</td>'
        f'<td>{html.escape(str(r["phone"]))}</td><td>{r["event_id"]}</td>'
        f'<td>{html.escape(str(r["status"]))}</td></tr>' for r in rows)
    body = f"""
<h1>后台 · 全部报名</h1>
<div class="card">
  <table>
    <tr><th>设备</th><th>姓名</th><th>手机号</th><th>活动</th><th>状态</th></tr>
    {table}
  </table>
</div>
"""
    return respond(page("后台", body, device, back_of(request)), device, back_of(request))
