-- Purpose: ADS decision/match audit tables + query indexes.
-- Module: apps.agri_kg.db.migrations
-- Public: ads.decision_event, ads.standard_match_log

CREATE TABLE IF NOT EXISTS ads.decision_event (
    event_id      VARCHAR(64) PRIMARY KEY,
    plot_id       VARCHAR(32) NOT NULL,
    crop_id       VARCHAR(32) NOT NULL,
    crop_stage    VARCHAR(32),
    event_type    VARCHAR(32) NOT NULL,
    event_ts      TIMESTAMPTZ NOT NULL DEFAULT now(),
    reason        TEXT,
    action        JSONB NOT NULL DEFAULT '{}'::jsonb,
    matched_rules JSONB NOT NULL DEFAULT '[]'::jsonb
);

CREATE TABLE IF NOT EXISTS ads.standard_match_log (
    log_id     BIGSERIAL PRIMARY KEY,
    plot_id    VARCHAR(32) NOT NULL,
    crop_id    VARCHAR(32) NOT NULL,
    stage_code VARCHAR(32),
    rule_id    VARCHAR(64) NOT NULL,
    rule_type  VARCHAR(16) NOT NULL,
    metrics    JSONB NOT NULL DEFAULT '{}'::jsonb,
    matched_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Soft refs by design (audit must survive plot/crop renames); indexed for lookup
CREATE INDEX IF NOT EXISTS idx_decision_event_plot_ts
    ON ads.decision_event (plot_id, event_ts DESC);

CREATE INDEX IF NOT EXISTS idx_match_log_plot_ts
    ON ads.standard_match_log (plot_id, matched_at DESC);

CREATE INDEX IF NOT EXISTS idx_match_log_rule
    ON ads.standard_match_log (rule_id);

COMMENT ON TABLE ads.decision_event IS 'Human/system decision audit trail';
COMMENT ON TABLE ads.standard_match_log IS 'Per-rule match hits from standard matcher';
COMMENT ON COLUMN ads.decision_event.plot_id IS 'Soft reference to ods.plot.plot_id';
COMMENT ON COLUMN ads.standard_match_log.plot_id IS 'Soft reference to ods.plot.plot_id';
