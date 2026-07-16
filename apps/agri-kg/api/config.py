"""
config.py — 环境变量配置
模块：api
职责：只从环境读取库连接；默认主机为 Compose 服务名 agri-db（禁止依赖宿主机 PG）
"""

import os


def _require(name: str) -> str:
    value = os.getenv(name)
    if not value:
        raise RuntimeError(f"Missing required environment variable: {name}")
    return value


# Compose 内固定为 agri-db；不设 localhost / 宿主机 IP 默认值
POSTGRES_HOST = _require("POSTGRES_HOST")
POSTGRES_PORT = int(os.getenv("POSTGRES_PORT", "5432"))
POSTGRES_DB = _require("POSTGRES_DB")
POSTGRES_USER = _require("POSTGRES_USER")
POSTGRES_PASSWORD = _require("POSTGRES_PASSWORD")

API_HOST = os.getenv("API_HOST", "0.0.0.0")
API_PORT = int(os.getenv("API_PORT", "8080"))

# 品种 ID → 标准表名（与 dws.standard_catalog 对齐；catalog 优先）
CROP_STD_TABLE = {
    "CORN_GRAIN": "std_corn_grain_moisture",
    "CORN_SILAGE": "std_corn_grain_moisture",
    "CORN_FRESH": "std_corn_grain_moisture",
}
