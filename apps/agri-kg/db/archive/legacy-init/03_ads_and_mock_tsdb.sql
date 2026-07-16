-- 03_ads_and_mock_tsdb.sql
-- 模块：决策审计表 + 模拟时序视图（对接演示）
-- 职责：记录匹配结果；模拟已有 TSDB 的最新读数

CREATE SCHEMA IF NOT EXISTS mock_tsdb;

CREATE TABLE IF NOT EXISTS ads.decision_event (
    event_id        VARCHAR(64) PRIMARY KEY,
    plot_id         VARCHAR(32) NOT NULL,
    crop_id         VARCHAR(32) NOT NULL,
    crop_stage      VARCHAR(32),
    event_type      VARCHAR(32) NOT NULL,
    event_ts        TIMESTAMPTZ DEFAULT now(),
    reason          TEXT,
    action          JSONB DEFAULT '{}'::jsonb,
    matched_rules   JSONB DEFAULT '[]'::jsonb
);

CREATE TABLE IF NOT EXISTS ads.standard_match_log (
    log_id          BIGSERIAL PRIMARY KEY,
    plot_id         VARCHAR(32) NOT NULL,
    crop_id         VARCHAR(32) NOT NULL,
    stage_code      VARCHAR(32),
    rule_id         VARCHAR(64) NOT NULL,
    rule_type       VARCHAR(16) NOT NULL,
    metrics         JSONB DEFAULT '{}'::jsonb,
    matched_at      TIMESTAMPTZ DEFAULT now()
);

-- 模拟已有 TSDB：最新地块指标（生产环境改为读外部视图/API）
CREATE TABLE IF NOT EXISTS mock_tsdb.plot_latest_metrics (
    plot_id             VARCHAR(32) PRIMARY KEY REFERENCES ods.plot(plot_id),
    soil_moisture       REAL NOT NULL,
    soil_temp           REAL,
    soil_ec             REAL,
    rain_mm_24h         REAL DEFAULT 0,
    rain_days_forecast  INT DEFAULT 0,
    observed_at         TIMESTAMPTZ DEFAULT now()
);

CREATE OR REPLACE VIEW mock_tsdb.v_plot_context AS
SELECT
    p.plot_id,
    p.plot_name,
    p.soil_texture,
    p.irrigation_type,
    cis.crop_id,
    cis.crop_instance_id,
    cis.sow_date,
    cis.current_stage,
    m.soil_moisture,
    m.soil_temp,
    m.soil_ec,
    m.rain_mm_24h,
    m.rain_days_forecast,
    m.observed_at
FROM ods.plot p
JOIN dws.crop_instance_state cis ON cis.plot_id = p.plot_id
LEFT JOIN mock_tsdb.plot_latest_metrics m ON m.plot_id = p.plot_id;
