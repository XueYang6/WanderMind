# WanderMind

一个用于沉淀学习记录、知识笔记、博客文章和 Agent 实验的个人网站。仓库按产品边界分为独立的 `frontend` 与 `backend`，根目录只负责跨端工程编排。

## 技术栈

- Web：Nuxt 4、Vue 3、TypeScript
- API：Python 3.13、FastAPI、Pydantic、SQLAlchemy Async
- Agent：LangChain 1.x，可通过模型字符串接入不同提供方
- 数据库：PostgreSQL 17、SQLAlchemy Async、asyncpg
- 工程化：pnpm workspace、Ruff、Pytest、ESLint、Docker Compose

## 快速开始

推荐使用完全容器化方式，只需要 Docker Desktop、OrbStack 或其他兼容 Docker Compose 的运行环境：

```bash
./docker-start.sh
```

`docker-start.sh` 只负责本地开发：首次运行时从 `.env.example` 创建本地 `.env`，构建并依次启动 PostgreSQL、FastAPI 与 Nuxt，并等待三个服务全部健康。

启动后访问：

- 网站：http://localhost:3000
- API：http://localhost:8000
- Swagger：http://localhost:8000/docs

本地配置默认只监听 `127.0.0.1`。云服务器部署使用服务器自己的 `.env`，可将前后端改为监听 `0.0.0.0`；PostgreSQL 应继续由 `POSTGRES_BIND_HOST=127.0.0.1` 限制在服务器本机。

停止服务但保留数据库：

```bash
./docker-start.sh stop
```

## 配置 Agent

本地开发编辑根目录 `.env`；云端则编辑服务器项目目录自己的 `.env`。以下是 OpenAI 提供方示例：

```dotenv
LLM_MODEL=openai:gpt-4.1-mini
OPENAI_API_KEY=your-key
```

没有配置 `LLM_MODEL` 时，其他 API 和页面仍可正常工作，Agent 接口会明确返回未配置状态。

## 公网访问与 CORS

`CORS_ORIGINS` 未配置或留空时，后端会按 `*` 处理，允许任意网站的浏览器页面跨域调用公开 API。云服务器 `.env` 可配置为：

```dotenv
BIND_HOST=0.0.0.0
POSTGRES_BIND_HOST=127.0.0.1
CORS_ORIGINS=
```

通配模式下不会启用跨域凭证。如果未来使用 Cookie 登录，应改为明确的站点列表，例如 `CORS_ORIGINS=["https://wandermind.example.com"]`，届时后端会允许跨域凭证。

CORS 只控制浏览器的跨域访问，不负责让服务连通公网。正式上线还需配置云安全组或防火墙、域名、HTTPS 和反向代理；同时应先为内容写入及 Agent 接口补充鉴权和限流。

## 云服务器发布

云服务器是 `x86_64` 架构且资源有限，因此不会在服务器上构建镜像。根目录 `sync.sh` 将流程拆分为本地构建同步和云端自动部署两个阶段，连接参数单独保存在 `sync.env`：

```dotenv
SYNC_SSH_TARGET=WanderMind
SYNC_PUBLIC_HOST=154.8.232.169
SYNC_REMOTE_DIR=/data/workspace/WanderMind
SYNC_TARGET_PLATFORM=linux/amd64
SYNC_IMAGE_PREFIX=wandermind
```

`sync.env` 已加入 `.gitignore`，不会提交或同步到服务器；仓库只保留 `sync.env.example`。

在本地启动 Docker Desktop 或 OrbStack，然后构建 `linux/amd64` 镜像、压缩并上传：

```bash
./sync.sh --push
```

`--push` 会执行以下操作：

1. 在本机构建 `linux/amd64` 的 Nuxt 与 FastAPI 镜像；
2. 通过 rsync 按 `.gitignore` 规则同步代码到 `/data/workspace/WanderMind`；
3. 在任意目录层级排除并保护 `.env`、`.env.*` 和 `sync.env`，同时排除 `.git` 与 `.deploy`；
4. 压缩镜像、生成 SHA-256 并上传到 `.deploy/releases/<release>`。

也可以指定便于识别的版本号：

```bash
./sync.sh --push v0.1.0
```

上传成功后，在云服务器执行自动部署。省略版本号时会选择最新上传的 release：

```bash
ssh WanderMind
cd /data/workspace/WanderMind
./sync.sh --deploy
# 或：./sync.sh --deploy v0.1.0
```

服务器的 `/data/workspace/WanderMind/.env` 必须单独维护，`--push` 不会上传、覆盖或删除它。首次部署前可在服务器执行：

```bash
cd /data/workspace/WanderMind
cp .env.example .env
chmod 600 .env
vim .env
```

如果 `.env` 不存在，`--deploy` 会停止并提示配置。生产环境至少应设置强 `POSTGRES_PASSWORD`、`BIND_HOST=0.0.0.0`，并按需填写 COS、LLM 和 CORS 参数。

部署时会先校验 SHA-256、加载镜像，再通过健康检查切换服务。如果新版本失败，脚本会尝试恢复上一运行版本，并保留相关镜像和发布包用于排查。只有新版本健康后才会：

- 删除服务器上的旧 WanderMind 前后端镜像；
- 删除旧 release 目录和当前版本的压缩镜像包；
- 清理带有 WanderMind 项目标记的悬空镜像；
- 删除本地本次发布镜像、临时 Buildx 构建器及其构建缓存。

普通本地 `./docker-start.sh` 构建成功后也会清理 WanderMind 的旧悬空镜像。清理逻辑不会执行全局 `docker system prune`，因此不会误删服务器上其他项目的镜像或数据卷。PostgreSQL 数据卷始终保留。

三个容器默认资源上限如下，可在服务器 `.env` 中调整：

```dotenv
POSTGRES_MEMORY_LIMIT=384m
POSTGRES_CPU_LIMIT=0.75
BACKEND_MEMORY_LIMIT=768m
BACKEND_CPU_LIMIT=1.0
FRONTEND_MEMORY_LIMIT=384m
FRONTEND_CPU_LIMIT=0.5
```

## 配置腾讯云 COS

在根目录 `.env` 中填写公开的 COS Origin：

```dotenv
NUXT_PUBLIC_COS_BASE_URL=/cos
NUXT_COS_PROXY_TARGET=https://your-bucket-1250000000.cos.ap-shanghai.myqcloud.com

COS_REGION=ap-shanghai
COS_BUCKET=your-bucket-1250000000
COS_PUBLIC_BASE_URL=https://your-bucket-1250000000.cos.ap-shanghai.myqcloud.com
COS_SECRET_ID=
COS_SECRET_KEY=
```

前端通过 `/cos/**` 访问公开对象，Nuxt 服务端会将 `GET`、`HEAD` 请求代理到 COS，因此浏览器看到的是同源请求，不需要为公开资源处理浏览器跨域。代码中可使用 `useCosAssetUrl('images/avatar.webp')` 生成地址。

`COS_SECRET_ID` 和 `COS_SECRET_KEY` 只会注入后端，不能添加 `NUXT_PUBLIC_` 前缀。如果后续需要浏览器直传 COS，则还需要在 COS Bucket 控制台配置允许的 Origin、方法和请求头，并由后端签发临时凭证或预签名 URL。

## 常用命令

```bash
./docker-start.sh              # 构建并启动全部容器
./docker-start.sh restart      # 重建并重启
./docker-start.sh stop         # 停止服务，保留数据库
./docker-start.sh status       # 查看容器与健康状态
./docker-start.sh logs         # 跟踪全部日志
./docker-start.sh logs backend # 只跟踪后端日志
```

如果需要脱离容器开发代码，先准备一个 PostgreSQL 实例并配置根目录 `.env`，然后运行：

```bash
pnpm bootstrap
pnpm dev
pnpm check
```

## 目录结构

```text
WanderMind/
├── frontend/                     # Nuxt 前端应用
│   ├── app/
│   │   ├── assets/               # 全局样式和静态资源
│   │   ├── components/           # 可复用 UI 组件
│   │   ├── composables/          # 组合式逻辑和 API 客户端
│   │   ├── pages/                # 文件系统路由
│   │   ├── types/                # 前端领域类型
│   │   └── utils/                # 无状态工具函数
│   ├── nuxt.config.ts            # Nuxt 与代理配置
│   └── package.json              # 前端独立依赖和命令
├── backend/                      # FastAPI 后端应用
│   ├── src/wandermind_api/       # Python src-layout，避免导入歧义
│   │   ├── api/routes/           # HTTP 路由层
│   │   ├── core/                 # 配置、数据库等基础设施
│   │   ├── models/               # SQLAlchemy 持久化模型
│   │   ├── schemas/              # Pydantic 输入输出契约
│   │   └── services/             # 内容与 Agent 业务服务
│   ├── tests/                    # 后端自动化测试
│   └── pyproject.toml            # 后端独立依赖和工具配置
├── scripts/                      # 跨端初始化脚本
├── .env.example                  # 前端、后端和容器的统一配置模板
├── compose.yaml                  # 本地容器编排
├── docker-start.sh               # 容器启动、停止、检查与日志脚本
├── sync.sh                       # 本地构建同步与云端自动部署脚本
├── sync.env.example              # 同步连接参数模板，不包含应用配置
├── package.json                  # 根级统一开发命令
└── pnpm-workspace.yaml           # 前端 workspace 定义
```

## API 概览

- `GET /api/v1/health`：服务和数据库健康状态
- `GET /api/v1/content`：按 `blog`、`knowledge`、`learning` 查询内容
- `GET /api/v1/content/{slug}`：内容详情
- `POST /api/v1/content`：创建内容（上线前应增加鉴权）
- `GET /api/v1/agents/status`：Agent 配置状态
- `POST /api/v1/agents/chat`：调用 LangChain Agent

数据库结构由 `backend/migrations` 中的 Alembic 迁移管理。后端容器每次启动都会先执行 `alembic upgrade head`，迁移成功后才启动 API；空数据库随后会写入三条示例内容。

当前内容写接口未加鉴权，只适合本地开发；公开部署前请先增加管理员登录与权限校验。

## PostgreSQL

PostgreSQL 数据保存在 Compose 命名卷 `postgres-data` 中，执行普通的 `stop` 或 `restart` 不会删除数据。连接参数在根目录 `.env` 中维护，默认仅绑定 `127.0.0.1:5432`。

进入数据库控制台：

```bash
docker compose exec postgres psql -U wandermind -d wandermind
```

生产部署前必须修改 `POSTGRES_PASSWORD`；如需收紧 API 调用来源，再将 `CORS_ORIGINS` 配置为受信任域名列表。只有明确需要清空所有数据时才执行 `docker compose down -v`。
