# Purpose: agri-kg module overview inside the n17 monorepo.
# Module: apps.agri-kg
# Public: operator-facing pointers (no secrets)

# 农业知识图谱

源码在 `apps/agri-kg`，**数据库使用仓库唯一的 Postgres 服务 `db`**（与主站同一套账号库）。  
表落在 schema：`ods` · `dws` · `ads` · `mock_tsdb`（由 `agri-schema` 一次性灌入）。

## 入口

| 用途 | URL |
|------|-----|
| Dashboard（React 3D） | http://127.0.0.1:5173/agri |
| 旧静态 2D | http://127.0.0.1:18080/dashboard-2d |
| API `/dashboard` | 307 → React `/agri` |
| Health | http://127.0.0.1:18080/health |

## 启动

```bash
docker compose up -d db agri-schema agri-api
```
