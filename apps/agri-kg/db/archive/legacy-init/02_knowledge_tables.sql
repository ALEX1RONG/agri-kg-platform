-- 02_knowledge_tables.sql
-- 模块：农业知识图谱核心表
-- 职责：crop、生育期、标准目录、品种规则表结构

CREATE TABLE IF NOT EXISTS ods.plot (
    plot_id         VARCHAR(32) PRIMARY KEY,
    plot_name       VARCHAR(64) NOT NULL,
    longitude       DOUBLE PRECISION,
    latitude        DOUBLE PRECISION,
    soil_texture    INT,
    irrigation_type INT,
    area_mu         REAL,
    created_at      TIMESTAMPTZ DEFAULT now()
);

CREATE TABLE IF NOT EXISTS ods.crop (
    crop_id         VARCHAR(32) PRIMARY KEY,
    crop_name       VARCHAR(64) NOT NULL,
    variety         VARCHAR(64),
    variety_traits  JSONB DEFAULT '{}'::jsonb,
    growth_stages   JSONB DEFAULT '[]'::jsonb,
    created_at      TIMESTAMPTZ DEFAULT now()
);

CREATE TABLE IF NOT EXISTS ods.crop_stage_rules (
    rule_id         VARCHAR(64) PRIMARY KEY,
    crop_id         VARCHAR(32) NOT NULL REFERENCES ods.crop(crop_id),
    stage_code      VARCHAR(32) NOT NULL,
    stage_name      VARCHAR(64) NOT NULL,
    temp_min        REAL,
    temp_max        REAL,
    day_window_start INT,
    day_window_end   INT,
    risk_notes      JSONB DEFAULT '{}'::jsonb,
    UNIQUE (crop_id, stage_code)
);

CREATE TABLE IF NOT EXISTS dws.standard_catalog (
    catalog_id      VARCHAR(64) PRIMARY KEY,
    crop_id         VARCHAR(32) NOT NULL UNIQUE REFERENCES ods.crop(crop_id),
    table_name      VARCHAR(64) NOT NULL,
    version         INT DEFAULT 1,
    status          VARCHAR(16) DEFAULT 'ACTIVE',
    created_at      TIMESTAMPTZ DEFAULT now()
);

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

CREATE TABLE IF NOT EXISTS dws.crop_instance_state (
    crop_instance_id  VARCHAR(64) PRIMARY KEY,
    crop_id           VARCHAR(32) NOT NULL REFERENCES ods.crop(crop_id),
    plot_id           VARCHAR(32) NOT NULL REFERENCES ods.plot(plot_id),
    sow_date          DATE NOT NULL,
    current_stage     VARCHAR(32),
    accumulated_temp  REAL DEFAULT 0,
    computed_at       TIMESTAMPTZ DEFAULT now()
);
