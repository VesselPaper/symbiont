"""SQLAlchemy 模型 —— 与 database/schema.sql（MySQL）保持一致。"""
from datetime import datetime
from typing import Any, Optional

from sqlalchemy import BigInteger, DateTime, Integer, JSON, String, UniqueConstraint, func

# SQLite 只把 INTEGER PRIMARY KEY 当自增列，BIGINT 会报 NOT NULL 失败。
# 生产用 BIGINT，跑 SQLite 的测试用 INTEGER，两边都走同一个模型。
PkType = BigInteger().with_variant(Integer, 'sqlite')
from sqlalchemy.orm import Mapped, mapped_column

from .db import Base


class SaveData(Base):
    __tablename__ = "saves"
    __table_args__ = (
        UniqueConstraint("device_id", "slot", name="uk_saves_device_slot"),
    )

    id: Mapped[int] = mapped_column(PkType, primary_key=True, autoincrement=True)
    device_id: Mapped[str] = mapped_column(String(64), nullable=False)
    slot: Mapped[int] = mapped_column(Integer, nullable=False, default=1)
    save_data: Mapped[dict[str, Any]] = mapped_column(JSON, nullable=False)
    updated_at: Mapped[datetime] = mapped_column(
        DateTime, server_default=func.now(), onupdate=func.now()
    )


class GameEvent(Base):
    __tablename__ = "events"

    id: Mapped[int] = mapped_column(PkType, primary_key=True, autoincrement=True)
    event: Mapped[str] = mapped_column(String(64), nullable=False)
    payload: Mapped[Optional[dict[str, Any]]] = mapped_column(JSON, nullable=True)
    created_at: Mapped[datetime] = mapped_column(DateTime, server_default=func.now())
