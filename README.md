# agri-kg-platform

**农业智能终端壳层** — 知识图谱 · 提示词博物馆 · 任务中心  
一仓多服务，Docker Compose 一键起，共享 PostgreSQL。

[![Stack](https://img.shields.io/badge/stack-FastAPI%20%7C%20React%2019%20%7C%20Postgres%2016-0ea5e9)](https://github.com/ALEX1RONG/agri-kg-platform)
[![Orchestration](https://img.shields.io/badge/deploy-Docker%20Compose-2496ED?logo=docker&logoColor=white)](./docker-compose.yml)
[![License](https://img.shields.io/badge/license-Private%20portfolio-6b7280)](#)

> 简历 / 面试演示仓库：本地可复现 Demo。生产环境走私有 CI + 加密镜像部署，**本仓库不含任何真实密钥**。

---

## 为什么做这个

田间决策往往散落在 Excel、微信群和口头经验里。本项目把三件事接到同一套终端里：

1. **作物知识结构化** — Obsidian 农艺文档 → 图谱节点 / 农事任务 / 墒情规则  
2. **环境与阶段校核** — 输入温湿度，匹配标准库 NORM / ADVICE / ALERT，并挂出该阶段任务清单  
3. **田间任务闭环** — 项目 → 村 → 地块 → 流程拓扑（是/否分支），像指挥台而不是概念 PPT  

适合面试讲述：**全栈交付 + 领域建模 + 图谱可视化 + 可演示的业务闭环**。

---

## 界面速览

### 终端首页

![Home](docs/screenshots/01-home.png)

模块入口：农业知识图谱 · 提示词博物馆 · 任务中心 · 外链工作台（无人机报告 / 数据中台 / 田间实验室）。

### 农业知识图谱（所有种子总图）

![Agri KG](docs/screenshots/02-agri-kg.png)

- 玉米 / 向日葵 / 水稻合图：`所有种子 → 作物 → 用途 → S 阶段 → 任务`  
- 玉米另有墒情子阶段（VE–R6）与 31 条匹配规则  
- 工具栏选种子与阶段 → 填环境指标 → **运行匹配**

### 任务中心

![Task Center](docs/screenshots/03-task-center.png)

![Task list](docs/screenshots/05-task-flow.png)

项目 → 村 → 常规 / 预防 / 应急 → 地块级任务卡片（进度、班组、状态）。

### 提示词博物馆

![Prompt Library](docs/screenshots/04-prompt-library.png)

气象 / 土壤 / 虫情 / 孢子 / 球机五类设备「填空框」模版：System + User + 输出骨架，强调 **filler 不是 writer**。

---

## 架构

```mermaid
flowchart TB
  subgraph browser [Browser]
    WEB[Vite React 19]
  end
  subgraph compose [Docker Compose]
    WEB --> API[core api]
    WEB --> AGRI[agri-api]
    WEB --> FLOW[flow-api]
    WEB --> PLIB[plib-api]
    API --> DB[(PostgreSQL 16)]
    AGRI --> DB
    FLOW --> DB
    PLIB --> DB
    SCHEMA[agri / flow / plib schema jobs] --> DB
  end
```

| 服务 | 职责 |
|------|------|
| `web` | 终端壳层 + 图谱 / 任务 / 提示词 UI |
| `agri-api` | 知识图谱 JSON、场景匹配、概览统计 |
| `flow-api` | 任务中心：项目 / 村 / 分类 / 流程 run |
| `plib-api` | 提示词目录与正文 |
| `db` | **整仓共用一个 Postgres**（schema 隔离，不拆第二库） |

数据分层（agri）：`ods` 主数据 / `dws` 标准规则 / `ads` 匹配审计；版本化迁移 + seed ledger。

---

## 技术栈

| 层 | 选型 |
|----|------|
| API | Python 3.12 · FastAPI · asyncpg / Pydantic v2 |
| Web | TypeScript · Vite · React 19 · pnpm · force-graph |
| DB | PostgreSQL 16 · JSONB 条件匹配（`metric_satisfies`） |
| 编排 | Docker Compose only |
| 知识源 | Obsidian Markdown → 同步脚本生成 SQL seed |

---

## 亮点（面试可讲）

- **文档即知识库**：桌面 `种子/` 农艺文档解析进 PG；玉米墒情规则 + 向日葵/水稻管理阶段任务  
- **「所有种子」总图**：三作物一图浏览，匹配时再分选用途 / 阶段  
- **规则在库内算**：墒情 NORM/ADVICE/ALERT 用 Postgres JSONB 函数匹配，API 只编排结果与任务挂载  
- **任务中心闭环**：层级路由 + 流程图是/否分支 + 地块元数据松耦合  
- **工程纪律**：env 变量驱动、单 Postgres、文件头 / SRP、Demo 与 Live 边界文档化  

---

## 快速开始

### 前置

- Docker Desktop / Docker Compose  
- 本机端口：Web `5173`，各 API 由 `.env` 映射  

### 启动

```bash
git clone https://github.com/ALEX1RONG/agri-kg-platform.git
cd agri-kg-platform
cp .env.example .env
# 编辑 .env：填本地 POSTGRES_* 与可选 AI Key（变量名见 example，勿提交真实值）

docker compose up -d --build
```

打开：**http://127.0.0.1:5173/**

| 路径 | 说明 |
|------|------|
| `/` | 终端首页 |
| `/agri` | 知识图谱 + 场景匹配 |
| `/task-center` | 任务中心演示闭环 |
| `/prompt-library` | 提示词博物馆 |

健康检查（端口以你的 `.env` 为准）：

```bash
curl -s http://127.0.0.1:8000/health
curl -s http://127.0.0.1:18080/health
```

### 常见操作

```bash
# 重跑 agri 迁移 / seed（ledger 去重）
docker compose run --rm agri-schema

# 从桌面 Obsidian 文档重生向日葵/水稻 seed（本机路径需自备文档）
python3 apps/agri-kg/scripts/sync_sunflower_rice.py
```

---

## 仓库结构（节选）

```text
apps/
  agri-kg/          # 图谱 API · 迁移 · seed · 文档同步脚本
  task-center/      # 任务流 API · tc schema seed
  prompt-library/   # 提示词 API · content 填空框
  web/              # React 终端
  api/              # 壳层健康检查 API
deploy/             # schema 镜像 · 打包脚本（无密钥）
docs/
  screenshots/      # README 截图
  DEMO_VS_LIVE.md   # 演示 vs 线上边界
docker-compose.yml
.env.example        # 仅变量名与占位符
```

---

## 安全与隐私

本仓库为 **公开作品集**，刻意排除：

- `.env` / 真实 API Key / DB 密码  
- OCI 解密 `*.key`、`secrets/`  
- 含生产凭据的本地配置文档  

请只使用 `.env.example`。生产部署密钥仅存在于私有服务器环境文件，**不会**出现在 GitHub。

---

## 作者

**ALEX1RONG** — 全栈 / 农业 AI 应用方向  

- GitHub: [github.com/ALEX1RONG/agri-kg-platform](https://github.com/ALEX1RONG/agri-kg-platform)

欢迎 Star；面试可现场 `docker compose up` 演示。  

---

## License

Portfolio / interview demo. 业务数据与生产密钥不属于本仓库范围。
