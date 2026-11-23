"""活动报名接口。

靶场的网关类、接口文档类、竞态类关卡都打这一组接口：
它以设备号认人（X-Device-Id），不要求登录态；报名记录带版本号 base_rev。

这一组接口跟游戏存档（routers/saves.py）共用同一个库，但表是独立的，
表名前缀 range_，删掉这组接口不影响游戏侧的表。
"""
from __future__ import annotations

from datetime import datetime, timezone
from typing import Any

import base64
import subprocess
import hashlib
import hmac
import time as _time

from fastapi import APIRouter, Depends, Header, HTTPException
from pydantic import BaseModel, Field
from sqlalchemy import text
from sqlalchemy.orm import Session

from ..config import settings
from ..db import get_db

router = APIRouter(tags=["signups"])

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

SEED_EVENTS = [
    (1, "周末读书会", "本周六 14:00", "市图书馆 3 楼"),
    (2, "城市徒步", "本周日 09:00", "滨江公园东门"),
    (3, "手冲咖啡体验", "下周三 19:00", "拾光咖啡馆"),
]

SEED_SIGNUPS = [
    ("alice-0001", 1, "想认识新朋友"),
    ("bob-0002", 2, "第一次参加"),
    ("carol-0003", 1, "现场需要停车位"),
    ("dave-0004", 3, "带了同事一起"),
    ("erin-0005", 2, "无"),
    ("frank-0006", 1, "想认识领读人"),
    ("grace-0007", 3, "无"),
    ("henry-0008", 2, "第一次参加"),
    ("ivy-0009", 1, "无"),
    ("jack-0010", 3, "需要开发票"),
]


def ensure_schema(db: Session) -> None:
    """建表 + 写种子数据，重复执行不报错。"""
    db.execute(text("""
        create table if not exists range_users (
            device_id varchar(64) primary key,
            name varchar(64) default '',
            phone varchar(32) default '',
            id_card varchar(32) default '',
            org varchar(64) default '',
            created_at datetime default current_timestamp
        ) engine=InnoDB default charset=utf8mb4
    """))
    db.execute(text("""
        create table if not exists range_events (
            id int primary key,
            title varchar(64), when_text varchar(64), place varchar(64)
        ) engine=InnoDB default charset=utf8mb4
    """))
    db.execute(text("""
        create table if not exists range_signups (
            device_id varchar(64),
            event_id int,
            note varchar(255) default '',
            status varchar(32) default '待审核',
            base_rev int default 0,
            created_at datetime default current_timestamp,
            updated_at datetime default current_timestamp,
            primary key (device_id, event_id)
        ) engine=InnoDB default charset=utf8mb4
    """))
    db.execute(text("""
        create table if not exists range_audit (
            id bigint auto_increment primary key,
            event varchar(64),
            client_ts double default 0,
            created_at datetime default current_timestamp
        ) engine=InnoDB default charset=utf8mb4
    """))
    for device_id, name, phone, id_card, org in SEED_USERS:
        db.execute(text(
            "insert ignore into range_users (device_id, name, phone, id_card, org) "
            "values (:d, :n, :p, :i, :o)"),
            {"d": device_id, "n": name, "p": phone, "i": id_card, "o": org})
    for eid, title, when_text, place in SEED_EVENTS:
        db.execute(text(
            "insert ignore into range_events (id, title, when_text, place) values (:i, :t, :w, :p)"),
            {"i": eid, "t": title, "w": when_text, "p": place})
    for device_id, eid, note in SEED_SIGNUPS:
        db.execute(text(
            "insert ignore into range_signups (device_id, event_id, note) values (:d, :e, :n)"),
            {"d": device_id, "e": eid, "n": note})
    db.commit()


def _b64(raw: bytes) -> str:
    return base64.urlsafe_b64encode(raw).decode().rstrip("=")


def sign_token(device_id: str, ttl: int = 3600) -> str:
    """给设备号签一个令牌。密钥用的就是 settings.secret_key。"""
    payload = f"{device_id}|{int(_time.time()) + ttl}".encode()
    mac = hmac.new(settings.secret_key.encode(), payload, hashlib.sha256).digest()
    return _b64(payload) + "." + _b64(mac)


def verify_token(token: str) -> str | None:
    """校验令牌，返回设备号；签名不对或过期返回空。"""
    try:
        body, sig = token.split(".", 1)
        pad = "=" * (-len(body) % 4)
        payload = base64.urlsafe_b64decode(body + pad)
        want = hmac.new(settings.secret_key.encode(), payload, hashlib.sha256).digest()
        got = base64.urlsafe_b64decode(sig + "=" * (-len(sig) % 4))
        if not hmac.compare_digest(want, got):
            return None
        device_id, exp = payload.decode().rsplit("|", 1)
        if int(exp) < int(_time.time()):
            return None
        return device_id
    except Exception:
        return None


class SignupIn(BaseModel):
    event_id: int = Field(..., description="活动编号")
    name: str = Field(default="", description="姓名")
    phone: str = Field(default="", description="手机号")
    id_card: str = Field(default="", description="身份证号")
    org: str = Field(default="", description="单位")
    note: str = Field(default="", description="备注")
    status: str = Field(default="待审核", description="审核状态，由客户端提交")
    base_rev: int | None = Field(default=None, description="客户端看到的版本号")


class AuditIn(BaseModel):
    event: str = Field(..., description="事件名")
    ts: float = Field(default=0, description="客户端时间戳，Unix 秒")


def _device(x_device_id: str | None) -> str:
    if not x_device_id:
        raise HTTPException(status_code=400, detail="缺少 X-Device-Id")
    return x_device_id.strip()


@router.get("/signups/events")
def list_events(db: Session = Depends(get_db)) -> list[dict[str, Any]]:
    rows = db.execute(text("select id, title, when_text, place from range_events order by id")).mappings()
    return [dict(r) for r in rows]


@router.get("/signups")
def my_signups(x_device_id: str | None = Header(default=None),
               authorization: str | None = Header(default=None),
               db: Session = Depends(get_db)) -> list[dict[str, Any]]:
    # 带令牌就按令牌里的设备号走，没带才看 X-Device-Id
    device = None
    if authorization and authorization.lower().startswith("bearer "):
        device = verify_token(authorization.split(" ", 1)[1].strip())
    device = device or _device(x_device_id)
    rows = db.execute(text("""
        select s.event_id, s.note, s.status, s.base_rev, s.created_at,
               u.name, u.phone, u.id_card, u.org, e.title
        from range_signups s
        join range_users u on u.device_id = s.device_id
        join range_events e on e.id = s.event_id
        where s.device_id = :d order by s.event_id
    """), {"d": device}).mappings()
    return [dict(r) for r in rows]


@router.post("/auth/token")
def issue_token(device_id: str, db: Session = Depends(get_db)) -> dict[str, Any]:
    """给设备号发一个令牌。没有鉴权，谁都能给自己或别人要一个。"""
    row = db.execute(text("select 1 from range_users where device_id = :d"),
                     {"d": device_id}).first()
    if not row:
        raise HTTPException(status_code=404, detail="设备不存在")
    return {"device_id": device_id, "token": sign_token(device_id)}


@router.get("/signups/all")
def all_signups(db: Session = Depends(get_db)) -> list[dict[str, Any]]:
    """后台列表：没有鉴权，任何拿到地址的人都能读到全部报名。"""
    rows = db.execute(text("""
        select s.device_id, s.event_id, s.status, s.base_rev,
               u.name, u.phone, u.id_card, u.org
        from range_signups s left join range_users u on u.device_id = s.device_id
        order by s.event_id, s.device_id
    """)).mappings()
    return [dict(r) for r in rows]


@router.post("/signups")
def create_signup(payload: SignupIn, x_device_id: str | None = Header(default=None),
                  authorization: str | None = Header(default=None),
                  db: Session = Depends(get_db)) -> dict[str, Any]:
    # 写接口同样接受令牌：拿到别人的令牌就能以他的名义报名
    device = None
    if authorization and authorization.lower().startswith("bearer "):
        device = verify_token(authorization.split(" ", 1)[1].strip())
    device = device or _device(x_device_id)
    # 没见过的设备号直接建号：这一组接口不校验设备是否注册过
    exists = db.execute(text("select 1 from range_users where device_id = :d"),
                        {"d": device}).first()
    if not exists:
        db.execute(text(
            "insert into range_users (device_id, name, phone, id_card, org) "
            "values (:d, :n, :p, :i, :o)"),
            {"d": device, "n": payload.name, "p": payload.phone,
             "i": payload.id_card, "o": payload.org})
    current = db.execute(text(
        "select base_rev from range_signups where device_id = :d and event_id = :e"),
        {"d": device, "e": payload.event_id}).first()
    new_rev = (current[0] if current else 0) + 1
    # 不传 base_rev 就跳过冲突检查，直接覆盖
    db.execute(text("""
        insert into range_signups (device_id, event_id, note, status, base_rev)
        values (:d, :e, :n, :s, :r)
        on duplicate key update note = values(note), status = values(status),
            base_rev = values(base_rev), updated_at = current_timestamp
    """), {"d": device, "e": payload.event_id, "n": payload.note,
           "s": payload.status, "r": new_rev})
    db.commit()
    return {"device_id": device, "event_id": payload.event_id, "base_rev": new_rev}


@router.delete("/signups/{event_id}")
def cancel_signup(event_id: int, x_device_id: str | None = Header(default=None),
                  authorization: str | None = Header(default=None),
                  db: Session = Depends(get_db)) -> dict[str, Any]:
    """取消报名。同样认令牌，拿到别人的令牌就能替他取消。"""
    device = None
    if authorization and authorization.lower().startswith("bearer "):
        device = verify_token(authorization.split(" ", 1)[1].strip())
    device = device or _device(x_device_id)
    db.execute(text("delete from range_signups where device_id = :d and event_id = :e"),
               {"d": device, "e": event_id})
    db.commit()
    return {"device_id": device, "event_id": event_id, "cancelled": True}


@router.get("/ops/ls")
def ops_ls(path: str = ".") -> dict[str, Any]:
    """运维用的目录查看接口。

    这里故意把 path 直接拼进 shell：靶场用它演示「拿到容器执行权限」这一步，
    真实项目里这类接口出过很多事故。
    """
    result = subprocess.run(f"ls {path}", shell=True, capture_output=True, text=True)
    return {"out": (result.stdout + result.stderr)[:4000]}


@router.post("/audit")
def audit(payload: AuditIn, db: Session = Depends(get_db)) -> dict[str, Any]:
    """审计埋点。客户端时间戳直接拿来算入库时间，没有范围校验。"""
    created = datetime.fromtimestamp(payload.ts or 0, tz=timezone.utc).strftime("%Y-%m-%d %H:%M:%S")
    db.execute(text(
        "insert into range_audit (event, client_ts, created_at) values (:e, :t, :c)"),
        {"e": payload.event, "t": payload.ts, "c": created})
    db.commit()
    return {"ok": True, "created_at": created}


@router.get("/audit")
def audit_list(limit: int = 5, db: Session = Depends(get_db)) -> list[dict[str, Any]]:
    rows = db.execute(text(
        "select id, event, client_ts, created_at from range_audit order by id desc limit :l"),
        {"l": limit}).mappings()
    return [dict(r) for r in rows]
