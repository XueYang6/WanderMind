# WanderMind Backend

WanderMind 的 FastAPI 后端，采用 Python `src-layout`，使用 SQLAlchemy Async + asyncpg 访问 PostgreSQL，并将传输层、基础设施、持久化模型、API 契约与业务服务分离。

## 本目录职责

- `src/wandermind_api/api/routes`：HTTP 路由与状态码处理
- `src/wandermind_api/core`：环境配置、数据库连接等基础设施
- `src/wandermind_api/models`：SQLAlchemy 持久化模型
- `src/wandermind_api/schemas`：Pydantic API 输入输出契约
- `src/wandermind_api/services`：内容初始化与 Agent 业务逻辑
- `tests`：面向公开接口的自动化测试

后端配置与前端、Compose 共用仓库根目录 `.env`；COS Secret 只允许注入后端。统一安装和启动方式请参考仓库根目录的 `README.md`。
