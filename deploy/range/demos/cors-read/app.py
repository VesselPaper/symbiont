"""跨站读取的演示站：云聚 · 活动报名。

这一关只保留需要的页面：活动列表、账户资料。

坑在账户资料页：它给外部来源放开了跨站读取，还允许带 cookie。
别的网站只要在放行的来源上发一个 fetch，就能把姓名、手机号、单位读走。
"""

from __future__ import annotations

import os
import sqlite3
from pathlib import Path

from fastapi import FastAPI, Request
from fastapi.responses import HTMLResponse, JSONResponse
from fastapi.staticfiles import StaticFiles
from fastapi.templating import Jinja2Templates

BASE = Path(__file__).resolve().parent
DB_PATH = os.environ.get("DEMO_DB", "/data/cors.db")
LEVEL = os.environ.get("DEMO_LEVEL", "cors-read")
BACK = os.environ.get("DEMO_BACK", "http://127.0.0.1:18080/attack/")
CORS_ORIGIN = os.environ.get("DEMO_CORS_ORIGIN", "")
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
        create table if not exists events (
            id integer primary key, title text, when_text text, place text, intro text
        );
        create table if not exists devices (
            device_id text primary key, name text, phone text, org text, id_card text
        );
        """
    )
    # 老库没有 id_card 列，补上，不然下面带身份证号的种子数据插不进去
    if "id_card" not in {row[1] for row in conn.execute("pragma table_info(devices)")}:
        conn.execute("alter table devices add column id_card text default ''")
    conn.execute("insert or ignore into events values "
                 "(1, '周末读书会', '本周六 14:00', '市图书馆 3 楼', '一起读一本短篇集，现场有领读。')")
    conn.execute("insert or ignore into events values "
                 "(2, '城市徒步', '本周日 09:00', '滨江公园东门', '沿江走 8 公里，中途有补水点。')")
    conn.execute("insert or ignore into events values "
                 "(3, '手冲咖啡体验', '下周三 19:00', '拾光咖啡馆', '从磨豆到冲煮，带走一包样品。')")
    seed = [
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
    # 写明列名，顺序和表的列序不一致时不会把单位写进身份证号那一列
    conn.executemany(
        "insert or ignore into devices (device_id, name, phone, org, id_card) "
        "values (?, ?, ?, ?, ?)", seed)
    conn.commit()
    conn.close()


@app.on_event("startup")
def startup() -> None:
    Path(DB_PATH).parent.mkdir(parents=True, exist_ok=True)
    init_db()


@app.middleware("http")
async def add_cors_headers(request: Request, call_next):
    response = await call_next(request)
    # 放行外部来源，还允许带 cookie：这一关的坑就在这两行
    if CORS_ORIGIN:
        response.headers["Access-Control-Allow-Origin"] = CORS_ORIGIN
        response.headers["Access-Control-Allow-Credentials"] = "true"
        response.headers["Vary"] = "Origin"
    return response


def device_of(request: Request) -> str:
    return request.cookies.get("device") or DEFAULT_DEVICE


def mask_id_card(value: str) -> str:
    # 页面只露前 3 后 4，完整值留在库里，由 /api/profile 给前端
    text = (value or "").strip()
    if len(text) < 8:
        return text
    return text[:3] + "*" * (len(text) - 7) + text[-4:]


def render(request: Request, template: str, **context) -> HTMLResponse:
    payload = {"request": request, "level": LEVEL, "back": BACK}
    payload.update(context)
    response = templates.TemplateResponse(template, payload)
    if device := request.cookies.get("device"):
        response.set_cookie("device", device, httponly=False,
                            samesite="none" if CORS_ORIGIN else "lax",
                            secure=bool(CORS_ORIGIN))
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
    conn.close()
    response = render(request, "index.html", events=events)
    response.set_cookie("device", device, httponly=False,
                        samesite="none" if CORS_ORIGIN else "lax",
                        secure=bool(CORS_ORIGIN))
    return response


@app.get("/api/profile")
def api_profile(request: Request):
    # 账户页只显示脱敏身份证号，完整值由这个接口给前端用；接口同样被放行跨站读取
    device = device_of(request)
    conn = db()
    row = conn.execute("select name, phone, org, id_card from devices where device_id = ?",
                       (device,)).fetchone()
    conn.close()
    if not row:
        return JSONResponse({"name": "", "phone": "", "org": "", "id_card": ""})
    return JSONResponse({"name": row["name"], "phone": row["phone"],
                         "org": row["org"], "id_card": row["id_card"]})


@app.get("/account", response_class=HTMLResponse)
def account(request: Request) -> HTMLResponse:
    device = device_of(request)
    conn = db()
    row = conn.execute("select name, phone, org, id_card from devices where device_id = ?",
                       (device,)).fetchone()
    conn.close()
    response = render(request, "account.html",
                      name=row["name"] if row else "",
                      phone=row["phone"] if row else "",
                      org=row["org"] if row else "",
                      id_card=mask_id_card(row["id_card"]) if row else "")
    response.set_cookie("device", device, httponly=False,
                        samesite="none" if CORS_ORIGIN else "lax",
                        secure=bool(CORS_ORIGIN))
    return response
