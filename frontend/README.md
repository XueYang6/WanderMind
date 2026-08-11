# WanderMind Frontend

WanderMind 的 Nuxt 前端，遵循 Nuxt 4 的 `app/` 目录约定。

## 本目录职责

- `app/pages`：页面与路由入口
- `app/components`：无业务路由依赖的可复用界面组件
- `app/composables`：数据获取与可复用状态逻辑
- `app/types`：与后端 API 对齐的 TypeScript 类型
- `app/utils`：无副作用的格式化与辅助函数
- `app/assets`：全局样式和需要参与构建的资源

开发环境通过 Nuxt 的 `/api/**` 代理访问 FastAPI，通过 `/cos/**` 同源代理读取腾讯云 COS 公开对象，因此浏览器侧无需硬编码后端地址或处理公开资源跨域。所有环境变量统一维护在仓库根目录 `.env`，安装和启动方式请参考根目录 `README.md`。
