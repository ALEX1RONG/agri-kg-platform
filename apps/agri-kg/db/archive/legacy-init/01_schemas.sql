-- 01_schemas.sql
-- 模块：创建 ods / dws / ads schema
-- 职责：知识图谱 MVP 命名空间初始化

CREATE SCHEMA IF NOT EXISTS ods;
CREATE SCHEMA IF NOT EXISTS dws;
CREATE SCHEMA IF NOT EXISTS ads;

-- 知识层 MVP 使用标准 PostgreSQL，无需 TimescaleDB
