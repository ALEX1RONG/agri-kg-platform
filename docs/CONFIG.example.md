# n17 配置说明（无密钥，可提交）

完整带密钥的个人手账见本地文件 `docs/CONFIG.md`（已 gitignore，需自行保存备份）。

## 配置文件职责

| 文件 | 提交 | 内容 |
|------|------|------|
| `.env.example` | 是 | 变量名与本地脚手架默认值 |
| `.env` | 否 | 本机真实密钥与路径 |
| `docs/CONFIG.md` | 否 | 个人速查（含测试密钥） |
| `docs/CONFIG.example.md` | 是 | 本说明 |
| `docs/DEMO_VS_LIVE.md` | 是 | demo / 真数边界与村地块松耦合约定 |

## 必填环境变量

### 编排与端口

- `COMPOSE_PROJECT_NAME` — 默认 `n17`
- `DATA_ROOT` — 服务器 `/data/n17`；本地可用 `<repo>/.data`
- `BIND_HOST` — 容器内监听，通常 `0.0.0.0`
- `HOST_WEB_PORT` / `HOST_API_PORT` / `HOST_DB_PORT` — 宿主机映射端口
- `WEB_PORT` / `API_PORT` / `POSTGRES_PORT` — 容器内端口

### 数据库

- `POSTGRES_USER` / `POSTGRES_PASSWORD` / `POSTGRES_DB` / `POSTGRES_HOST=db`
- `DATABASE_URL` — 全仓共用，服务名必须是 `db`

本地默认：用户 `n17_user`，库 `n17`，本机映射 `15432`。  
**不要**为单个 app 再起 Postgres 容器。

### agri-kg

- 源码：`apps/agri-kg/`
- 连接共享 `db`；schema/seed 由 `agri-schema` 按版本账本自动灌入（`agri_meta.schema_migrations` / `seed_migrations`）
- `AGRI_API_PORT` / `HOST_AGRI_API_PORT`

### 前端

- `VITE_PUBLIC_API_BASE_URL` — **浏览器**访问 API 的地址（不是 Docker 服务名 `api`）

### AI / OSS

- `DASHSCOPE_API_KEY` / `DASHSCOPE_BASE_URL` / `DASHSCOPE_MODEL`
- `QIANWEN_API_KEY`
- `OSS_AK` / `OSS_SK` / `OSS_BUCKET` / `OSS_ENDPOINT`
- `WASTE_SYNC_TOKEN`

### 运行

- `APP_ENV` / `LOG_LEVEL` / `CORS_ORIGINS`

## 环境主机（仅作运维备忘）

| 角色 | 地址 |
|------|------|
| 测试 | `8.147.62.254` |
| 生产 | `8.130.101.155` |

密钥只放各机 env / 本机 `.env`，不要写进本文件。

## 依赖变更后

```bash
docker compose up -d --build api
```

仅改 `.env` 值时：

```bash
docker compose up -d api
```
