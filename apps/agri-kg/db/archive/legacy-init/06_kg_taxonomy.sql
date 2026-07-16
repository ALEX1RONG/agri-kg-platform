-- 06_kg_taxonomy.sql
-- 模块：知识图谱目录树（对齐 Obsidian「种子/玉米」文件夹结构）
-- 职责：ods.kg_node 目录节点、ods.mgmt_task 管理阶段任务、ods.stage_link 阶段对照

-- 目录树：玉米 → 用途(籽粒/青贮/鲜食) → S0-S5 / 墒情 → VE-R6
CREATE TABLE IF NOT EXISTS ods.kg_node (
    node_id       VARCHAR(64) PRIMARY KEY,
    parent_id     VARCHAR(64) REFERENCES ods.kg_node(node_id),
    node_type     VARCHAR(24) NOT NULL,
    node_code     VARCHAR(32),
    node_name     VARCHAR(128) NOT NULL,
    folder_path   VARCHAR(256),
    sort_order    INT DEFAULT 0,
    meta          JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at    TIMESTAMPTZ DEFAULT now(),
    CONSTRAINT kg_node_type_chk CHECK (
        node_type IN ('crop', 'use', 'mgmt_stage', 'moisture_branch', 'moisture_stage')
    )
);

CREATE INDEX IF NOT EXISTS idx_kg_node_parent ON ods.kg_node (parent_id, sort_order);
CREATE INDEX IF NOT EXISTS idx_kg_node_type ON ods.kg_node (node_type);

-- 管理阶段防御性任务（对应 S0-S5 文档中的「防御性任务」）
CREATE TABLE IF NOT EXISTS ods.mgmt_task (
    task_id         VARCHAR(64) PRIMARY KEY,
    use_code        VARCHAR(16) NOT NULL,
    stage_code      VARCHAR(8) NOT NULL,
    task_name       VARCHAR(128) NOT NULL,
    time_window     VARCHAR(128),
    execution_std   TEXT,
    defense_purpose TEXT,
    sort_order      INT DEFAULT 0,
    meta            JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at      TIMESTAMPTZ DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_mgmt_task_use_stage ON ods.mgmt_task (use_code, stage_code, sort_order);

-- S 管理阶段 ↔ 墒情监测阶段 对照（来自 20-生育期说明）
CREATE TABLE IF NOT EXISTS ods.stage_link (
    link_id           VARCHAR(64) PRIMARY KEY,
    use_code          VARCHAR(16) NOT NULL DEFAULT 'GRAIN',
    mgmt_stage_code   VARCHAR(8) NOT NULL,
    moisture_stage_code VARCHAR(8) NOT NULL,
    link_note         VARCHAR(256)
);

-- 籽粒玉米墒情标准表（原 std_corn_xianyu_335，对齐 籽粒/墒情/）
CREATE TABLE IF NOT EXISTS dws.std_corn_grain_moisture (
    rule_id           VARCHAR(64) PRIMARY KEY,
    rule_type         VARCHAR(16) NOT NULL CHECK (rule_type IN ('NORM', 'ADVICE', 'ALERT')),
    stage_code        VARCHAR(32) NOT NULL,
    rule_name         VARCHAR(128) NOT NULL,
    scope             JSONB NOT NULL DEFAULT '{}'::jsonb,
    condition         JSONB NOT NULL DEFAULT '{}'::jsonb,
    action            JSONB NOT NULL DEFAULT '{}'::jsonb,
    priority          INT DEFAULT 0,
    confidence_weight REAL DEFAULT 0.5,
    source            VARCHAR(16) DEFAULT 'RULE',
    feedback_count    INT DEFAULT 0,
    is_active         BOOLEAN DEFAULT true,
    created_at        TIMESTAMPTZ DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_std_corn_grain_moist ON dws.std_corn_grain_moisture (stage_code, rule_type, is_active);

-- crop_stage_rules 增加阶段类型字段（mgmt / moisture）
ALTER TABLE ods.crop_stage_rules
    ADD COLUMN IF NOT EXISTS stage_kind VARCHAR(16) DEFAULT 'moisture';

ALTER TABLE ods.crop_stage_rules
    ADD COLUMN IF NOT EXISTS use_code VARCHAR(16);

ALTER TABLE ods.crop
    ADD COLUMN IF NOT EXISTS use_code VARCHAR(16);

ALTER TABLE ods.crop
    ADD COLUMN IF NOT EXISTS parent_crop_id VARCHAR(32);
