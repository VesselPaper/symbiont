# 后端 server（FastAPI）

提供远程存档与统计埋点 REST API。账号注册登录与排行榜只有设计与表结构，尚未实现。

## 本地运行

```powershell
python -m venv server/.venv                                    # 建立虚拟环境
server\.venv\Scripts\pip install -r server\requirements.txt    # 安装依赖
server\.venv\Scripts\python -m uvicorn app.main:app --reload --port 8000 --app-dir server   # 启动服务
```

也可执行 `scripts/run_server.ps1` 完成上述启动。接口文档位于 http://127.0.0.1:8000/docs。

## 测试

```powershell
server\.venv\Scripts\python -m pytest server -v   # 运行后端测试
```

## 结构

```
server/
├── app/
│   ├── main.py        入口（挂载路由、OpenAPI 元信息）
│   ├── config.py      配置（SYMBIONT_ 环境变量覆盖）
│   ├── db.py          引擎、会话、依赖
│   ├── deps.py        路由公共依赖：设备校验、槽位校验、客户端地址
│   ├── models.py      SQLAlchemy 模型，对齐 database/schema.sql
│   └── routers/       路由：health、saves、events 三个；auth 与 leaderboard 未实现
├── tests/             pytest
├── requirements.txt
└── pytest.ini
```

## 接口范围

已实现健康探针、远程存档读写、统计埋点批量上报。未实现账号注册登录与排行榜。

WebSocket 不做，单机模式没有实时需求。
