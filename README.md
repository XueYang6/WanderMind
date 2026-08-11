# WanderMind

一个用于沉淀学习记录、知识笔记、博客文章和 Agent 实验的个人网站。仓库按产品边界分为独立的 `frontend` 与 `backend`，根目录只负责跨端工程编排。

## 技术栈

- Web：Nuxt 4、Vue 3、TypeScript
- API：Python 3.13、FastAPI、Pydantic、SQLAlchemy Async
- Agent：LangChain 1.x，可通过模型字符串接入不同提供方
- 数据库：本地默认使用 `backend/data/wandermind.db`，可通过 `DATABASE_URL` 切换 PostgreSQL
- 工程化：pnpm workspace、Ruff、Pytest、ESLint、Docker Compose

## 快速开始

要求：Node.js 24+、pnpm 10+、Python 3.13+。

```bash
pnpm bootstrap
pnpm dev
```

启动后访问：

- 网站：http://localhost:3000
- API：http://localhost:8000
- Swagger：http://localhost:8000/docs

`pnpm bootstrap` 会安装前端依赖、创建 `backend/.venv`、安装后端依赖，并从示例创建本地环境文件（不会覆盖已有文件）。

## 配置 Agent

编辑 `backend/.env`，至少配置模型和对应提供方的密钥。以下是 OpenAI 提供方示例：

```dotenv
LLM_MODEL=openai:gpt-4.1-mini
OPENAI_API_KEY=your-key
```

没有配置 `LLM_MODEL` 时，其他 API 和页面仍可正常工作，Agent 接口会明确返回未配置状态。

## 常用命令

```bash
pnpm dev          # 同时启动 Web 和 API
pnpm dev:frontend # 仅启动 Nuxt
pnpm dev:backend  # 仅启动 FastAPI
pnpm build        # 构建 Nuxt 生产包
pnpm check        # 依次执行 lint、类型检查和测试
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
├── compose.yaml                  # 本地容器编排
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

首次启动后端时会自动建表并写入三条示例内容。当前内容写接口未加鉴权，只适合本地开发；公开部署前请先增加管理员登录与权限校验。

## Docker

```bash
docker compose up --build
```

容器模式下 SQLite 数据存放在命名卷中。生产环境建议切换 PostgreSQL，并把前后端分别构建、部署。
