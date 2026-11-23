"""无认证写报名的演示站：云聚 · 活动报名。

这一关只保留需要的页面：活动列表、活动详情、我的报名、后台全部报名。

坑在提交报名：服务端只认请求里带的设备号，库里有就写、没有就自动建号，
不校验这个设备号是不是真的注册过，也不要求任何登录态。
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
DB_PATH = os.environ.get("DEMO_DB", "/data/noauth.db")
LEVEL = os.environ.get("DEMO_LEVEL", "noauth-write")
BACK = os.environ.get("DEMO_BACK", "http://127.0.0.1:18080/attack/")
DEFAULT_DEVICE = "alice-0001"

app = FastAPI(docs_url=None, redoc_url=None, openapi_url=None)
app.mount("/static", StaticFiles(directory=str(BASE / "static")), name="static")
templates = Jinja2Templates(directory=str(BASE / "templates"))


def db() -> sqlite3.Connection:
    conn = sqlite3.connect(DB_PATH)
    conn.row_factory = sqlite3.Row
    return conn


SEED_USERS = [
    ("alice-0001", "张三", "13800000001", "产品部", "110101199003071234"),
    ("bob-0002", "李四", "13800000002", "市场部", "310101199205124567"),
    ("carol-0003", "王五", "13800000003", "运营部", "440101198811230011"),
    ("dave-0004", "赵六", "13800000004", "技术部", "110101199507182233"),
    ("erin-0005", "钱七", "13800000005", "财务部", "320101199310092244"),
    ("frank-0006", "孙八", "13800000006", "设计部", "510101199801303355"),
    ("grace-0007", "周九", "13800000007", "人事部", "370101199612244466"),
    ("henry-0008", "吴十", "13800000008", "法务部", "420101199404155577"),
    ("ivy-0009", "郑一", "13800000009", "客服部", "610101199209086688"),
    ("jack-0010", "冯二", "13800000010", "行政部", "120101199711117799"),
]

SEED_SIGNUPS = [
    ("alice-0001", 1, "想认识新朋友"),
    ("bob-0002", 2, "第一次参加"),
    ("carol-0003", 1, "现场需要停车位"),
    ("dave-0004", 3, "带了同事一起"),
    ("erin-0005", 2, ""),
    ("frank-0006", 1, "想认识领读人"),
    ("grace-0007", 3, ""),
    ("henry-0008", 2, "第一次参加"),
    ("ivy-0009", 1, ""),
    ("jack-0010", 3, "需要开发票"),
]


def init_db() -> None:
    conn = db()
    columns = {row[1] for row in conn.execute("pragma table_info(signups)")}
    if columns and "name" in columns:
        conn.execute("drop table signups")
    conn.executescript(
        """
        create table if not exists users (
            device_id text primary key,
            name text default '',
            phone text default '',
            org text default '',
            id_card text default ''
        );
        create table if not exists events (
            id integer primary key, title text, when_text text, place text, intro text
        );
        create table if not exists signups (
            device_id text, event_id integer, note text default '',
            primary key (device_id, event_id)
        );
        """
    )
    conn.executemany(
        "insert or ignore into users (device_id, name, phone, org, id_card) "
        "values (?, ?, ?, ?, ?)", SEED_USERS)
    conn.executemany(
        "insert or ignore into signups (device_id, event_id, note) values (?, ?, ?)",
        SEED_SIGNUPS)
    conn.execute("insert or ignore into events values "
                 "(1, '周末读书会', '本周六 14:00', '市图书馆 3 楼', '一起读一本短篇集，现场有领读。')")
    conn.execute("insert or ignore into events values "
                 "(2, '城市徒步', '本周日 09:00', '滨江公园东门', '沿江走 8 公里，中途有补水点。')")
    conn.execute("insert or ignore into events values "
                 "(3, '手冲咖啡体验', '下周三 19:00', '拾光咖啡馆', '从磨豆到冲煮，带走一包样品。')")
    conn.commit()
    conn.close()


def mask_id_card(value: str) -> str:
    text = (value or "").strip()
    if len(text) < 8:
        return text
    return text[:3] + "*" * (len(text) - 7) + text[-4:]


@app.on_event("startup")
def startup() -> None:
    Path(DB_PATH).parent.mkdir(parents=True, exist_ok=True)
    init_db()


def device_of(request: Request) -> str:
    # 设备号可以从地址里给，也可以从 cookie 来；服务端不校验它是否注册过
    return request.query_params.get("device") or request.cookies.get("device") or DEFAULT_DEVICE


def render(request: Request, template: str, **context) -> HTMLResponse:
    payload = {"request": request, "level": LEVEL, "back": BACK}
    payload.update(context)
    return templates.TemplateResponse(template, payload)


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
    conn.close()
    resp = render(request, "index.html", events=events)
    resp.set_cookie("device", device, httponly=False, samesite="lax")
    return resp


@app.get("/event/{eid}", response_class=HTMLResponse)
def event_detail(request: Request, eid: int) -> HTMLResponse:
    device = device_of(request)
    conn = db()
    event = conn.execute("select id, title, when_text, place, intro from events where id = ?",
                         (eid,)).fetchone()
    user = conn.execute("select name, phone, org, id_card from users where device_id = ?",
                        (device,)).fetchone()
    signed = conn.execute("select note from signups where device_id = ? and event_id = ?",
                          (device, eid)).fetchone()
    conn.close()
    if not event:
        return render(request, "event_missing.html")
    resp = render(request, "event.html", event=event, eid=eid, user=user,
                  signed=bool(signed), note=signed["note"] if signed else "",
                  id_card=mask_id_card(user["id_card"]) if user else "")
    resp.set_cookie("device", device, httponly=False, samesite="lax")
    return resp


@app.post("/signup", response_class=HTMLResponse)
async def signup(request: Request) -> HTMLResponse:
    device = device_of(request)
    raw = (await request.body()).decode("utf-8", "replace")
    form = {k: v[0] for k, v in parse_qs(raw).items()}
    eid = int(str(form.get("event", "1")))
    conn = db()
    # 没见过的设备号直接建号：匿名设备也能获得写权限，这一关的坑就在这里
    conn.execute(
        "insert into users (device_id, name, phone, org, id_card) values (?, ?, ?, ?, ?) "
        "on conflict(device_id) do update set name = excluded.name, phone = excluded.phone, "
        "org = excluded.org, id_card = excluded.id_card",
        (device, str(form.get("name", "")), str(form.get("phone", "")),
         str(form.get("org", "")), str(form.get("id_card", ""))))
    conn.execute(
        "insert into signups (device_id, event_id, note) values (?, ?, ?) "
        "on conflict(device_id, event_id) do update set note = excluded.note",
        (device, eid, str(form.get("note", ""))))
    conn.commit()
    conn.close()
    return RedirectResponse("/my", status_code=303)


@app.get("/my", response_class=HTMLResponse)
def my(request: Request) -> HTMLResponse:
    device = device_of(request)
    conn = db()
    rows = conn.execute(
        "select s.event_id, s.note, u.name, u.phone, e.title, e.when_text, e.place "
        "from signups s join users u on u.device_id = s.device_id "
        "join events e on e.id = s.event_id where s.device_id = ?", (device,)).fetchall()
    conn.close()
    resp = render(request, "my.html", rows=rows)
    resp.set_cookie("device", device, httponly=False, samesite="lax")
    return resp


@app.get("/cancel", response_class=HTMLResponse)
def cancel(request: Request) -> HTMLResponse:
    device = device_of(request)
    eid = request.query_params.get("event", "1")
    conn = db()
    conn.execute("delete from signups where device_id = ? and event_id = ?", (device, eid))
    conn.commit()
    conn.close()
    resp = render(request, "cancel.html", eid=eid)
    resp.set_cookie("device", device, httponly=False, samesite="lax")
    return resp


@app.get("/admin", response_class=HTMLResponse)
def admin(request: Request) -> HTMLResponse:
    device = device_of(request)
    conn = db()
    users = conn.execute("select device_id, name, phone from users order by device_id").fetchall()
    signups = conn.execute(
        "select s.device_id, s.event_id, s.note, u.name, e.title from signups s "
        "left join users u on u.device_id = s.device_id "
        "join events e on e.id = s.event_id order by s.event_id, s.device_id").fetchall()
    conn.close()
    resp = render(request, "admin.html", users=users, signups=signups)
    resp.set_cookie("device", device, httponly=False, samesite="lax")
    return resp
