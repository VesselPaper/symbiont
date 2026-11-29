"""路由公共依赖：设备识别、槽位校验、客户端地址。

远程存档与统计埋点原来各写一份设备校验，健康探针又单独写了一份取客户端地址。
这些逻辑与具体业务无关，统一放在这里，路由层只关心自己的请求与响应。
"""
from fastapi import Header, HTTPException, Request
from sqlalchemy.orm import Session

from .models import User

## 与客户端 MAX_SLOTS=3 对齐
MAX_SLOT_INDEX = 2

DEVICE_ID_MIN = 8
DEVICE_ID_MAX = 64
ANONYMOUS_PREFIX = "device:"


def require_device(x_device_id: str | None) -> str:
    """取出并校验 X-Device-Id。缺失或长度不对都返回 400，而不是 500。"""
    if not x_device_id:
        raise HTTPException(status_code=400, detail="缺少 X-Device-Id")
    cleaned = x_device_id.strip()
    if not (DEVICE_ID_MIN <= len(cleaned) <= DEVICE_ID_MAX):
        raise HTTPException(status_code=400, detail="X-Device-Id 长度不合法")
    return cleaned


def device_header(x_device_id: str | None = Header(default=None)) -> str:
    """作为依赖注入使用时的薄包装，让路由签名只写一个参数。"""
    return require_device(x_device_id)


def check_slot(slot: int) -> int:
    """槽位号越界返回 422，与 FastAPI 的校验失败保持同一档状态码。"""
    if slot < 0 or slot > MAX_SLOT_INDEX:
        raise HTTPException(status_code=422, detail=f"槽位必须在 0..{MAX_SLOT_INDEX} 之间")
    return slot


def user_for_device(db: Session, device_id: str) -> User:
    """按设备 id 取匿名用户，没有就建一条。

    密码占位为 !，匿名设备不可登录；账号体系接上时由用户主动绑定。
    """
    username = ANONYMOUS_PREFIX + device_id
    user = db.query(User).filter(User.username == username).one_or_none()
    if user is None:
        user = User(username=username, password_hash="!")
        db.add(user)
        db.commit()
        db.refresh(user)
    return user


def client_ip(request: Request) -> str:
    """取客户端地址。

    经反向代理之后，后端看到的 peer 是代理自己，真实来源在 X-Forwarded-For 与
    X-Real-IP 里。这里优先读头部，取第一个值（最左边是原始客户端）。
    头部本身可以伪造，只有"代理是自己部署的、并且会覆盖这两个头"时才可信。
    """
    forwarded = request.headers.get("x-forwarded-for", "")
    if forwarded:
        return forwarded.split(",")[0].strip()

    real_ip = request.headers.get("x-real-ip", "")
    if real_ip:
        return real_ip.strip()

    return request.client.host if request.client else ""
