"""系统探针路由。"""
import os

from fastapi import APIRouter, Request

from ..deps import client_ip

router = APIRouter(tags=["system"])


@router.get("/health")
@router.get("/healthz")
def health(request: Request) -> dict:
    """存活探针（docker-compose 健康检查、nginx upstream 摘除、监控统一入口）。

    instance 在负载均衡下用来看清这一次是哪台后端接的；单机运行时为空。
    """
    return {
        "status": "ok",
        "service": "symbiont-server",
        "version": "0.1.0",
        "instance": os.environ.get("SYMBIONT_INSTANCE", ""),
        "client_ip": client_ip(request),
    }
