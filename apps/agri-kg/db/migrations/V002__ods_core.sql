-- Purpose: ODS core master data — plot, crop, stage windows.
-- Module: apps.agri_kg.db.migrations
-- Public: ods.plot, ods.crop, ods.crop_stage_rules

CREATE TABLE IF NOT EXISTS ods.plot (
    plot_id         VARCHAR(32) PRIMARY KEY,
    plot_name       VARCHAR(64) NOT NULL,
    longitude       DOUBLE PRECISION,
    latitude        DOUBLE PRECISION,
    soil_texture    INT,
    irrigation_type INT,
    area_mu         REAL,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS ods.crop (
    crop_id         VARCHAR(32) PRIMARY KEY,
    crop_name       VARCHAR(64) NOT NULL,
    variety         VARCHAR(64),
    use_code        VARCHAR(16),
    parent_crop_id  VARCHAR(32) REFERENCES ods.crop (crop_id),
    variety_traits  JSONB NOT NULL DEFAULT '{}'::jsonb,
    growth_stages   JSONB NOT NULL DEFAULT '[]'::jsonb,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS ods.crop_stage_rules (
    rule_id          VARCHAR(64) PRIMARY KEY,
    crop_id          VARCHAR(32) NOT NULL REFERENCES ods.crop (crop_id),
    stage_code       VARCHAR(32) NOT NULL,
    stage_name       VARCHAR(64) NOT NULL,
    stage_kind       VARCHAR(16) NOT NULL DEFAULT 'moisture'
        CHECK (stage_kind IN ('mgmt', 'moisture')),
    use_code         VARCHAR(16),
    temp_min         REAL,
    temp_max         REAL,
    day_window_start INT,
    day_window_end   INT,
    risk_notes       JSONB NOT NULL DEFAULT '{}'::jsonb,
    UNIQUE (crop_id, stage_code)
);

COMMENT ON TABLE ods.plot IS 'Physical field / land parcel';
COMMENT ON TABLE ods.crop IS 'Crop or use-variant node (e.g. CORN, CORN_GRAIN)';
COMMENT ON TABLE ods.crop_stage_rules IS 'Management or moisture stage windows per crop';
COMMENT ON COLUMN ods.crop.use_code IS 'GRAIN | SILAGE | FRESH | NULL for parent crop';
COMMENT ON COLUMN ods.crop_stage_rules.stage_kind IS 'mgmt = S0-S5; moisture = VE-R6';
