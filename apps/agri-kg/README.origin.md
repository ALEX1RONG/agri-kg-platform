# 农业知识图谱 · 本地 Docker MVP

> 独立项目，与 Obsidian 架构文档分离。  
> **只建知识层** + 模拟 TSDB；演示「标准库匹配 → 农事建议」。

## 快速启动（阿里云源）

```bash
cd /Users/alex/Desktop/agri-knowledge-graph
cp .env.example .env
chmod +x scripts/restart.sh
./scripts/restart.sh
```

或手动：

```bash
docker compose down
docker compose pull
docker compose up -d --build
```

### 镜像来源

| 组件 | 说明 |
|------|------|
| PostgreSQL | `postgres:16-alpine`（小镜像，经国内前缀加速） |
| Adminer | `adminer:4` |
| pip | **阿里云** `mirrors.aliyun.com` |
| Docker 拉取 | 默认 `docker.m.daocloud.io/library/` 前缀 |

`.env` 中 `DOCKER_MIRROR_PREFIX` 控制 Docker 镜像前缀。

### 阿里云 Docker 加速（推荐）

1. 打开 [容器镜像服务 - 镜像加速器](https://cr.console.aliyun.com/cn-hangzhou/instances/mirrors)
2. 复制你的专属地址，如 `https://abc123.mirror.aliyuncs.com`
3. Docker Desktop → **Settings → Docker Engine**，粘贴 `config/docker-daemon.example.json` 内容并替换 `YOUR_ID`
4. Apply & Restart 后，`.env` 可设 `DOCKER_MIRROR_PREFIX=`（留空，走加速器）

```bash
chmod +x scripts/restart.sh
./scripts/restart.sh
```

## 验证

```bash
# 健康检查
curl http://localhost:18080/health

# 匹配演示（演示地块 soil_moisture=22.5 → 应命中 VT 干旱 ALERT）
curl http://localhost:18080/v1/advice/match/PLOT_DEMO_001
```

## 端口与可视化

| 服务 | 地址 | 用途 |
|------|------|------|
| **知识图谱 Dashboard** | http://localhost:18080/dashboard | 关系图 + 规则表 + 匹配演示 |
| API 文档 | http://localhost:18080/docs | Swagger |
| **Adminer 查表** | http://localhost:18081 | 浏览器直接看 PG 表 |
| PostgreSQL | `localhost:15432` | DBeaver / psql |

### Adminer 登录

| 字段 | 值 |
|------|-----|
| 系统 | PostgreSQL |
| 服务器 | `postgres` |
| 用户名 | `.env` → `POSTGRES_USER` |
| 密码 | `.env` → `POSTGRES_PASSWORD` |
| 数据库 | `agri_kg` |

重点 schema：`ods` · `dws` · `ads` · `mock_tsdb`

## 目录

```
agri-knowledge-graph/
├── docker-compose.yml
├── db/init/          # SQL 初始化（知识表 + 样板规则）
├── api/              # 匹配引擎演示
├── PROMPTS.md        # 可复用 Cursor 提示词
└── data/             # 持久化（gitignore）
```

## 与生产 TSDB 对接

将 `mock_tsdb.plot_latest_metrics` 替换为外部只读视图或 API 适配层，知识表不动。

详见 `PROMPTS.md` 中的对接提示词。
