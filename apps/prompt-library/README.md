# Purpose: Prompt Library domain — fill-frame museum for AIoT device remarks.
# Module: apps.prompt-library
# Public: content tree + Postgres `plib` + browse API

## Catalog (no graph yet)

```text
content/
  agri_aiot/                 # 农业设备 AI 研判（对齐 saas_ai_device_remarks）
    weather/                 # Weather_station · 24h
    soil/                    # Soil_sensor · 24h
    pest/                    # Pest_analysis_device · 5 日 + VL
    spore/                   # Spore_trap_Device · 5 日 + VL
    vision/                  # Auto_tracking_PTZ_camera · 最新图
```

Each category folder:

| File | Role |
|------|------|
| `meta.json` | code / device_type / window / tags（机器目录） |
| `fill_frame.md` | 填空框正文（人读 + 入库） |

## Postgres (`plib`)

| Table | Role |
|-------|------|
| `plib.collection` | 馆分区（如 agri_aiot） |
| `plib.category` | 设备类目 + `device_type` 唯一业务键 |
| `plib.prompt` | 提示词正文、`parts` JSONB、tags、全文检索 |

内容以 `content/` 为源；`plib-schema` 每次应用后 **upsert** 进库（方便改 md 立刻生效）。

## Local

```bash
docker compose up -d plib-schema plib-api
# Web: /prompt-library  （proxy /plib-api）
```
