-- Purpose: DWS standards catalog, grain moisture rules, crop instance state.
-- Module: apps.agri_kg.db.migrations
-- Public: dws.standard_catalog, dws.std_corn_grain_moisture, dws.crop_instance_state

CREATE TABLE IF NOT EXISTS dws.standard_catalog (
    catalog_id VARCHAR(64) PRIMARY KEY,
    crop_id    VARCHAR(32) NOT NULL UNIQUE REFERENCES ods.crop (crop_id),
    table_name VARCHAR(64) NOT NULL
        CHECK (table_name IN ('std_corn_grain_moisture')),
    version    INT NOT NULL DEFAULT 1,
    status     VARCHAR(16) NOT NULL DEFAULT 'ACTIVE',
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Canonical moisture standard for grain corn (matched by agri-api via catalog.table_name)
CREATE TABLE IF NOT EXISTS dws.std_corn_grain_moisture (
    rule_id           VARCHAR(64) PRIMARY KEY,
    rule_type         VARCHAR(16) NOT NULL CHECK (rule_type IN ('NORM', 'ADVICE', 'ALERT')),
    stage_code        VARCHAR(32) NOT NULL,
    rule_name         VARCHAR(128) NOT NULL,
    scope             JSONB NOT NULL DEFAULT '{}'::jsonb,
    condition         JSONB NOT NULL DEFAULT '{}'::jsonb,
    action            JSONB NOT NULL DEFAULT '{}'::jsonb,
    priority          INT NOT NULL DEFAULT 0,
    confidence_weight REAL NOT NULL DEFAULT 0.5,
    source            VARCHAR(16) NOT NULL DEFAULT 'RULE',
    feedback_count    INT NOT NULL DEFAULT 0,
    is_active         BOOLEAN NOT NULL DEFAULT true,
    created_at        TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_std_corn_grain_moist
    ON dws.std_corn_grain_moisture (stage_code, rule_type, is_active);

CREATE TABLE IF NOT EXISTS dws.crop_instance_state (
    crop_instance_id VARCHAR(64) PRIMARY KEY,
    crop_id          VARCHAR(32) NOT NULL REFERENCES ods.crop (crop_id),
    plot_id          VARCHAR(32) NOT NULL REFERENCES ods.plot (plot_id),
    sow_date         DATE NOT NULL,
    current_stage    VARCHAR(32),
    accumulated_temp REAL NOT NULL DEFAULT 0,
    computed_at      TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_crop_instance_plot
    ON dws.crop_instance_state (plot_id);

COMMENT ON TABLE dws.standard_catalog IS 'Maps crop_id → dws.<table_name> rule set used by matcher';
COMMENT ON TABLE dws.std_corn_grain_moisture IS 'NORM/ADVICE/ALERT rules for grain-corn moisture stages';
COMMENT ON TABLE dws.crop_instance_state IS 'Which crop+stage is active on a plot';
COMMENT ON COLUMN dws.std_corn_grain_moisture.condition IS 'JSON predicates e.g. {"soil_moisture":{"min":24,"max":40}}';
