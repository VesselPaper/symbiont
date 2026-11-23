"""点击劫持的演示站：云聚 · 活动报名。

这一关只保留需要的页面：活动列表、我的报名。

坑在我的报名页：底部那条「取消报名」是固定定位，位置可以精确算出来；
页面响应又没有 X-Frame-Options，别的网站能把它套进 iframe，
再盖一个透明层和一个诱饵按钮，用户点下去就点到「取消报名」上。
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
DB_PATH = os.environ.get("DEMO_DB", "/data/clickjack.db")
LEVEL = os.environ.get("DEMO_LEVEL", "clickjack")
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
    ("alice-0001", "张三", "13800000001", "110101199003071234", "产品部"),
    ("bob-0002", "李四", "13800000002", "310101199205124567", "市场部"),
    ("carol-0003", "王五", "13800000003", "440101198811230011", "运营部"),
    ("dave-0004", "赵六", "13800000004", "110101199507182233", "技术部"),
    ("erin-0005", "钱七", "13800000005", "320101199310092244", "财务部"),
    ("frank-0006", "孙八", "13800000006", "510101199801303355", "设计部"),
    ("grace-0007", "周九", "13800000007", "370101199612244466", "人事部"),
    ("henry-0008", "吴十", "13800000008", "420101199404155577", "法务部"),
    ("ivy-0009", "郑一", "13800000009", "610101199209086688", "客服部"),
    ("jack-0010", "冯二", "13800000010", "120101199711117799", "行政部"),
]

# 十条报名记录，分在三个活动上。名单页和后台读的就是这张表。
SEED_SIGNUPS = [
    ("alice-0001", 1), ("bob-0002", 2), ("carol-0003", 1), ("dave-0004", 3),
    ("erin-0005", 2), ("frank-0006", 1), ("grace-0007", 3), ("henry-0008", 2),
    ("ivy-0009", 1), ("jack-0010", 3),
]


def init_db() -> None:
    conn = db()
    # 账户资料从 users 表读，报名记录只在 signups 里存一条引用。
    # 老库的 signups 把姓名手机号也塞在报名记录里，这里直接重建，免得两份数据对不上。
    columns = {row[1] for row in conn.execute("pragma table_info(signups)")}
    if columns and "name" in columns:
        conn.execute("drop table signups")
    conn.executescript(
        """
        create table if not exists users (
            device_id text primary key,
            name text default '',
            phone text default '',
            id_card text default '',
            org text default ''
        );
        create table if not exists events (
            id integer primary key, title text, when_text text, place text, intro text
        );
        create table if not exists signups (
            device_id text, event_id integer,
            primary key (device_id, event_id)
        );
        """
    )
    conn.executemany("insert or ignore into users values (?, ?, ?, ?, ?)", SEED_USERS)
    conn.executemany("insert or ignore into signups values (?, ?)", SEED_SIGNUPS)
    conn.execute("insert or ignore into events values "
                 "(1, '周末读书会', '本周六 14:00', '市图书馆 3 楼', '一起读一本短篇集，现场有领读。')")
    conn.execute("insert or ignore into events values "
                 "(2, '城市徒步', '本周日 09:00', '滨江公园东门', '沿江走 8 公里，中途有补水点。')")
    conn.execute("insert or ignore into events values "
                 "(3, '手冲咖啡体验', '下周三 19:00', '拾光咖啡馆', '从磨豆到冲煮，带走一包样品。')")
    conn.commit()
    conn.close()


def mask_id_card(value: str) -> str:
    # 身份证号只露前 3 位和后 4 位，中间用 * 顶掉。页面上给人看的就是这一串，
    # 数据库里存的还是完整值，泄漏时丢的是整号。
    text = (value or "").strip()
    if len(text) < 8:
        return text
    return text[:3] + "*" * (len(text) - 7) + text[-4:]


@app.on_event("startup")
def startup() -> None:
    Path(DB_PATH).parent.mkdir(parents=True, exist_ok=True)
    init_db()


def device_of(request: Request) -> str:
    return request.cookies.get("device") or DEFAULT_DEVICE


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
    signed = conn.execute("select 1 from signups where device_id = ? and event_id = ?",
                          (device, eid)).fetchone()
    conn.close()
    if not event:
        return render(request, "event_missing.html")
    resp = render(request, "event.html", event=event, user=user, signed=bool(signed),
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
    # 账户里已经有资料就直接报名，表单只在第一次填资料时出现
    user = conn.execute("select 1 from users where device_id = ?", (device,)).fetchone()
    if not user:
        conn.execute(
            "insert into users (device_id, name, phone, id_card, org) values (?, ?, ?, ?, ?)",
            (device, str(form.get("name", "")), str(form.get("phone", "")),
             str(form.get("id_card", "")), str(form.get("org", ""))))
    conn.execute("insert or ignore into signups (device_id, event_id) values (?, ?)", (device, eid))
    conn.commit()
    conn.close()
    return RedirectResponse("/my", status_code=303)


@app.get("/my", response_class=HTMLResponse)
def my(request: Request) -> HTMLResponse:
    device = device_of(request)
    conn = db()
    rows = conn.execute(
        "select s.event_id, u.name, u.phone, e.title, e.when_text, e.place "
        "from signups s join users u on u.device_id = s.device_id "
        "join events e on e.id = s.event_id where s.device_id = ?", (device,)).fetchall()
    conn.close()
    resp = render(request, "my.html", rows=rows)
    resp.set_cookie("device", device, httponly=False, samesite="lax")
    return resp


@app.get("/cancel", response_class=HTMLResponse)
def cancel(request: Request) -> HTMLResponse:
    # 取消只认 cookie 里的设备，不校验来源，也不要求二次确认
    device = device_of(request)
    eid = request.query_params.get("event", "1")
    conn = db()
    conn.execute("delete from signups where device_id = ? and event_id = ?", (device, eid))
    conn.commit()
    conn.close()
    return render(request, "cancel.html", eid=eid)


@app.get("/account", response_class=HTMLResponse)
def account(request: Request) -> HTMLResponse:
    device = device_of(request)
    conn = db()
    row = conn.execute("select name, phone, org, id_card from users where device_id = ?",
                       (device,)).fetchone()
    conn.close()
    if not row:
        # 账户没了就一直是这个状态，刷新也一样：注销是不可撤销的
        return render(request, "account_deleted.html")
    resp = render(request, "account.html", row=row, id_card=mask_id_card(row["id_card"]))
    resp.set_cookie("device", device, httponly=False, samesite="lax")
    return resp


@app.post("/account/delete", response_class=HTMLResponse)
def account_delete(request: Request) -> HTMLResponse:
    # 只认同源的 POST：别的网站直接提交表单会被挡掉，这一关留下的坑只有「被嵌进 iframe 里点」。
    # 没了这层校验，这一关就变成跨站请求伪造，和下一关混在一起。
    origin = request.headers.get("origin")
    if origin and origin != f"http://127.0.0.1:19002":
        return HTMLResponse("forbidden", status_code=403)
    device = device_of(request)
    conn = db()
    conn.execute("delete from signups where device_id = ?", (device,))
    conn.execute("delete from users where device_id = ?", (device,))
    conn.commit()
    conn.close()
    resp = render(request, "account_deleted.html")
    resp.delete_cookie("device")
    return resp
