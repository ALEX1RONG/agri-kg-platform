-- Purpose: harden columns/indexes for DBs that started on legacy init.
-- Module: apps.agri_kg.db.migrations
-- Public: additive ALTERs only (safe on fresh + existing)

ALTER TABLE ods.crop
    ADD COLUMN IF NOT EXISTS use_code VARCHAR(16);

ALTER TABLE ods.crop
    ADD COLUMN IF NOT EXISTS parent_crop_id VARCHAR(32);

ALTER TABLE ods.crop_stage_rules
    ADD COLUMN IF NOT EXISTS stage_kind VARCHAR(16) DEFAULT 'moisture';

ALTER TABLE ods.crop_stage_rules
    ADD COLUMN IF NOT EXISTS use_code VARCHAR(16);

-- parent FK if missing (ignore failure on broken legacy rows)
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint WHERE conname = 'crop_parent_crop_id_fkey'
    ) THEN
        BEGIN
            ALTER TABLE ods.crop
                ADD CONSTRAINT crop_parent_crop_id_fkey
                FOREIGN KEY (parent_crop_id) REFERENCES ods.crop (crop_id);
        EXCEPTION WHEN others THEN
            RAISE NOTICE 'skip parent_crop_id FK: %', SQLERRM;
        END;
    END IF;
END $$;

CREATE INDEX IF NOT EXISTS idx_crop_instance_plot ON dws.crop_instance_state (plot_id);
CREATE INDEX IF NOT EXISTS idx_decision_event_plot_ts ON ads.decision_event (plot_id, event_ts DESC);
CREATE INDEX IF NOT EXISTS idx_match_log_plot_ts ON ads.standard_match_log (plot_id, matched_at DESC);
CREATE INDEX IF NOT EXISTS idx_match_log_rule ON ads.standard_match_log (rule_id);
CREATE INDEX IF NOT EXISTS idx_stage_link_mgmt ON ods.stage_link (use_code, mgmt_stage_code);

COMMENT ON SCHEMA ods IS 'Operational knowledge master: plots, crops, KG tree, stage rules';
COMMENT ON SCHEMA dws IS 'Derived warehouse: standard rule tables, crop instance state, catalog';
COMMENT ON SCHEMA ads IS 'Application decision audit logs (match/decision events)';
COMMENT ON SCHEMA mock_tsdb IS 'Demo stand-in for an external time-series store';
