"""跨站请求伪造（CSRF）的演示站：云聚 · 活动报名。

这一关只保留需要的页面：活动列表、活动详情、提交报名、我的报名、取消报名。

三处文件各管一件事，巡场改代码时按这个找：
    app.py             路由、数据库读写、判断逻辑
    templates/*.html   页面结构
    static/site.css    样式

坑在取消报名：它被写成 GET，一条链接就能替别人取消报名。
受害者只要打开攻击者的页面，浏览器带着自己的 cookie 发一次 GET，报名就没了。
服务端不看来源、不看是不是本人点的，只看 cookie。

数据库是这个演示站自己的，放在 /data/csrf.db，重置时整个文件删掉重建。
"""

from __future__ import annotations

import os
import sqlite3
from pathlib import Path
from urllib.parse import parse_qs

from fastapi import FastAPI, Request
from fastapi.responses import HTMLResponse, JSONResponse, RedirectResponse
from fastapi.staticfiles import StaticFiles
from fastapi.templating import Jinja2Templates

BASE = Path(__file__).resolve().parent
DB_PATH = os.environ.get("DEMO_DB", "/data/csrf.db")
LEVEL = os.environ.get("DEMO_LEVEL", "csrf")
BACK = os.environ.get("DEMO_BACK", "http://127.0.0.1:18080/attack/")
DEFAULT_DEVICE = "alice-0001"

app = FastAPI(docs_url=None, redoc_url=None, openapi_url=None)
app.mount("/static", StaticFiles(directory=str(BASE / "static")), name="static")
templates = Jinja2Templates(directory=str(BASE / "templates"))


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
            id_card text default '',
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
    # 老库没有 id_card 列，补上，不然下面带身份证号的种子数据插不进去
    if "id_card" not in {row[1] for row in conn.execute("pragma table_info(devices)")}:
        conn.execute("alter table devices add column id_card text default ''")
    conn.execute("insert or ignore into events values "
                 "(1, '周末读书会', '本周六 14:00', '市图书馆 3 楼', 40, '一起读一本短篇集，现场有领读。')")
    conn.execute("insert or ignore into events values "
                 "(2, '城市徒步', '本周日 09:00', '滨江公园东门', 30, '沿江走 8 公里，中途有补水点。')")
    conn.execute("insert or ignore into events values "
                 "(3, '手冲咖啡体验', '下周三 19:00', '拾光咖啡馆', 20, '从磨豆到冲煮，带走一包样品。')")
    seed = [
        ("alice-0001", "张三", "13800000001", "110101199003071234", "产品部", 1, "想认识新朋友"),
        ("bob-0002", "李四", "13800000002", "310101199205124567", "市场部", 2, "第一次参加"),
        ("carol-0003", "王五", "13800000003", "440101198811230011", "运营部", 1, "现场需要停车位"),
        ("dave-0004", "赵六", "13800000004", "110101199507182233", "技术部", 3, "带了同事一起"),
        ("erin-0005", "钱七", "13800000005", "320101199310092244", "财务部", 2, ""),
        ("frank-0006", "孙八", "13800000006", "510101199801303355", "设计部", 1, "想认识领读人"),
        ("grace-0007", "周九", "13800000007", "370101199612244466", "人事部", 3, ""),
        ("henry-0008", "吴十", "13800000008", "420101199404155577", "法务部", 2, "第一次参加"),
        ("ivy-0009", "郑一", "13800000009", "610101199209086688", "客服部", 1, ""),
        ("jack-0010", "冯二", "13800000010", "120101199711117799", "行政部", 3, "需要开发票"),
    ]
    for device_id, name, phone, id_card, org, eid, note in seed:
        # 资料只存 devices 一张表，报名记录只留一条引用，避免两份数据对不上
        conn.execute("insert or ignore into devices (device_id, name, phone, org, id_card) "
                     "values (?, ?, ?, ?, ?)",
                     (device_id, name, phone, org, id_card))
        conn.execute("insert or ignore into signups (device_id, event_id) values (?, ?)",
                     (device_id, eid))
    conn.commit()
    conn.close()


@app.on_event("startup")
def startup() -> None:
    Path(DB_PATH).parent.mkdir(parents=True, exist_ok=True)
    init_db()


def device_of(request: Request) -> str:
    return request.cookies.get("device") or DEFAULT_DEVICE


def mask_id_card(value: str) -> str:
    # 身份证号只露前 3 位和后 4 位，页面上给人看的是这一串，库里存的是完整值
    text = (value or "").strip()
    if len(text) < 8:
        return text
    return text[:3] + "*" * (len(text) - 7) + text[-4:]


def render(request: Request, template: str, **context) -> HTMLResponse:
    payload = {"request": request, "level": LEVEL, "back": BACK}
    payload.update(context)
    return templates.TemplateResponse(template, payload)


def respond(response: HTMLResponse, device: str) -> HTMLResponse:
    if device:
        response.set_cookie("device", device, httponly=False, samesite="lax")
    return response


@app.get("/healthz", include_in_schema=False)
def healthz() -> JSONResponse:
    return JSONResponse({"status": "ok"})


@app.get("/__reset", include_in_schema=False)
def reset() -> JSONResponse:
    try:
        os.remove(DB_PATH)
    except FileNotFoundError:
        pass
    init_db()
    return JSONResponse({"ok": True})


@app.post("/__reset", include_in_schema=False)
def reset_post() -> JSONResponse:
    return reset()


@app.get("/", response_class=HTMLResponse)
def home(request: Request) -> HTMLResponse:
    device = device_of(request)
    conn = db()
    events = conn.execute("select id, title, when_text, place, intro from events order by id").fetchall()
    mine = conn.execute(
        "select s.event_id, s.status, e.title from signups s join events e on e.id = s.event_id "
        "where s.device_id = ? order by s.event_id", (device,)).fetchall()
    conn.close()
    return respond(render(request, "index.html", events=events, mine=mine), device)


@app.get("/event/{eid}", response_class=HTMLResponse)
def event_detail(request: Request, eid: int) -> HTMLResponse:
    device = device_of(request)
    conn = db()
    event = conn.execute("select id, title, when_text, place, intro from events where id = ?",
                         (eid,)).fetchone()
    user = conn.execute("select name, phone, org, id_card from devices where device_id = ?",
                        (device,)).fetchone()
    signed = conn.execute("select status from signups where device_id = ? and event_id = ?",
                          (device, eid)).fetchone()
    conn.close()
    if not event:
        return respond(render(request, "event_missing.html"), device)
    status = signed["status"] if signed else "未报名"
    return respond(render(request, "event.html", event=event, eid=eid, user=user,
                          signed=bool(signed), status=status,
                          id_card=mask_id_card(user["id_card"]) if user else ""), device)


@app.post("/signup", response_class=HTMLResponse)
async def signup(request: Request) -> HTMLResponse:
    device = device_of(request)
    raw = (await request.body()).decode("utf-8", "replace")
    form = {k: v[0] for k, v in parse_qs(raw).items()}
    eid = int(str(form.get("event", "1")))
    conn = db()
    # 账户里已有资料就直接建报名关系，表单只在第一次填资料时出现
    user = conn.execute("select 1 from devices where device_id = ? and name != ''",
                        (device,)).fetchone()
    if not user:
        conn.execute(
            "insert into devices (device_id, name, phone, org, id_card) values (?, ?, ?, ?, ?) "
            "on conflict(device_id) do update set name = excluded.name, phone = excluded.phone, "
            "org = excluded.org, id_card = excluded.id_card",
            (device, str(form.get("name", "")), str(form.get("phone", "")),
             str(form.get("org", "")), str(form.get("id_card", ""))))
    conn.execute("insert or ignore into signups (device_id, event_id) values (?, ?)", (device, eid))
    conn.commit()
    conn.close()
    return RedirectResponse("/my", status_code=303)


@app.get("/my", response_class=HTMLResponse)
def my(request: Request) -> HTMLResponse:
    device = device_of(request)
    conn = db()
    rows = conn.execute(
        "select s.event_id, s.status, d.name, d.phone, d.org, e.title, e.when_text, e.place "
        "from signups s join devices d on d.device_id = s.device_id "
        "join events e on e.id = s.event_id where s.device_id = ? order by s.event_id",
        (device,)).fetchall()
    conn.close()
    return respond(render(request, "my.html", rows=rows), device)


@app.get("/cancel", response_class=HTMLResponse)
def cancel(request: Request) -> HTMLResponse:
    # 清掉报名只用一条 GET：没有令牌、不校验来源，跨站发一条链接就能替别人取消
    device = device_of(request)
    eid = request.query_params.get("event", "1")
    conn = db()
    conn.execute("delete from signups where device_id = ? and event_id = ?", (device, eid))
    conn.commit()
    conn.close()
    return respond(render(request, "cancel.html", eid=eid), device)
