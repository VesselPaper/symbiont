"""报名状态篡改的演示站：云聚 · 活动报名。

这一关只保留需要的页面：活动列表、活动详情、我的报名。

坑在报名表：审核状态是页面用一个隐藏字段带上来的，服务端照收。
把「待审核」改成「已通过」，再提交一次，审核这一步就跳过去了。

用户资料只存 users 一张表，报名记录只留一条引用；账户里已有资料时，
活动页直接给一个「报名」按钮，不再重复填表。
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
DB_PATH = os.environ.get("DEMO_DB", "/data/tamper.db")
LEVEL = os.environ.get("DEMO_LEVEL", "tamper")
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

# 十条报名记录，三条待审核、其余已通过；篡改那一条只动第一条
SEED_SIGNUPS = [
    ("alice-0001", 1, "待审核"),
    ("bob-0002", 2, "已通过"),
    ("carol-0003", 1, "已通过"),
    ("dave-0004", 3, "待审核"),
    ("erin-0005", 2, "已通过"),
    ("frank-0006", 1, "已通过"),
    ("grace-0007", 3, "待审核"),
    ("henry-0008", 2, "已通过"),
    ("ivy-0009", 1, "已通过"),
    ("jack-0010", 3, "已通过"),
]


def init_db() -> None:
    conn = db()
    # 老库把姓名手机号塞在报名记录里，这里直接重建，免得两份数据对不上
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
            device_id text, event_id integer,
            status text default '待审核',
            created_at text default (datetime('now', 'localtime')),
            primary key (device_id, event_id)
        );
        """
    )
    # 老库没有 created_at 列，补上，编辑页要把报名时间一起回传
    if "created_at" not in {row[1] for row in conn.execute("pragma table_info(signups)")}:
        conn.execute("alter table signups add column created_at text default ''")
    conn.executemany(
        "insert or ignore into users (device_id, name, phone, org, id_card) "
        "values (?, ?, ?, ?, ?)", SEED_USERS)
    conn.executemany(
        "insert or ignore into signups (device_id, event_id, status) values (?, ?, ?)",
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
    # 页面只露前 3 后 4，完整值留在库里
    text = (value or "").strip()
    if len(text) < 8:
        return text
    return text[:3] + "*" * (len(text) - 7) + text[-4:]


@app.on_event("startup")
def startup() -> None:
    Path(DB_PATH).parent.mkdir(parents=True, exist_ok=True)
    init_db()


def device_of(request: Request) -> str:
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
    signed = conn.execute("select status from signups where device_id = ? and event_id = ?",
                          (device, eid)).fetchone()
    conn.close()
    if not event:
        return render(request, "event_missing.html")
    status = signed["status"] if signed else "待审核"
    resp = render(request, "event.html", event=event, eid=eid, user=user,
                  signed=bool(signed), status=status,
                  id_card=mask_id_card(user["id_card"]) if user else "")
    resp.set_cookie("device", device, httponly=False, samesite="lax")
    return resp


@app.get("/event/{eid}/edit", response_class=HTMLResponse)
def event_edit(request: Request, eid: int) -> HTMLResponse:
    device = device_of(request)
    conn = db()
    event = conn.execute("select id, title from events where id = ?", (eid,)).fetchone()
    signup = conn.execute("select status, created_at from signups where device_id = ? and event_id = ?",
                          (device, eid)).fetchone()
    user = conn.execute("select name, phone, org from users where device_id = ?", (device,)).fetchone()
    conn.close()
    if not event or not signup:
        return render(request, "event_missing.html")
    resp = render(request, "edit.html", event=event, eid=eid, signup=signup, user=user)
    resp.set_cookie("device", device, httponly=False, samesite="lax")
    return resp


@app.post("/signup", response_class=HTMLResponse)
async def signup(request: Request) -> HTMLResponse:
    device = device_of(request)
    raw = (await request.body()).decode("utf-8", "replace")
    form = {k: v[0] for k, v in parse_qs(raw).items()}
    eid = int(str(form.get("event", "1")))
    # 状态由页面提交，服务端不校验：改状态那一关就出在这里
    status = str(form.get("status", "待审核"))
    conn = db()
    user = conn.execute("select 1 from users where device_id = ?", (device,)).fetchone()
    if not user:
        conn.execute(
            "insert into users (device_id, name, phone, org, id_card) values (?, ?, ?, ?, ?)",
            (device, str(form.get("name", "")), str(form.get("phone", "")),
             str(form.get("org", "")), str(form.get("id_card", ""))))
    conn.execute(
        "insert into signups (device_id, event_id, status) values (?, ?, ?) "
        "on conflict(device_id, event_id) do update set status = excluded.status",
        (device, eid, status))
    conn.commit()
    conn.close()
    return RedirectResponse("/my", status_code=303)


@app.get("/my", response_class=HTMLResponse)
def my(request: Request) -> HTMLResponse:
    device = device_of(request)
    conn = db()
    rows = conn.execute(
        "select s.event_id, s.status, u.name, u.phone, e.title, e.when_text, e.place "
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
