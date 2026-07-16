-- Purpose: soft map tc.plot ↔ ods.plot (no cross-schema FK; demo-updatable).
-- Module: apps.agri_kg.db.migrations
-- Public: agri_meta.plot_link

CREATE TABLE IF NOT EXISTS agri_meta.plot_link (
    id              TEXT PRIMARY KEY,
    tc_plot_id      TEXT NOT NULL,
    ods_plot_id     VARCHAR(32) NOT NULL,
    project_code    TEXT NOT NULL DEFAULT '',
    village_code    TEXT NOT NULL DEFAULT '',
    plot_code       TEXT NOT NULL DEFAULT '',
    -- active = use in demos; provisional = shared/placeholder; deprecated = ignore
    status          TEXT NOT NULL DEFAULT 'provisional'
        CHECK (status IN ('active', 'provisional', 'deprecated')),
    note            TEXT NOT NULL DEFAULT '',
    meta            JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at      TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT uq_agri_meta_plot_link_tc UNIQUE (tc_plot_id)
);

CREATE INDEX IF NOT EXISTS idx_agri_meta_plot_link_ods
    ON agri_meta.plot_link (ods_plot_id);

CREATE INDEX IF NOT EXISTS idx_agri_meta_plot_link_codes
    ON agri_meta.plot_link (project_code, village_code, plot_code);

COMMENT ON TABLE agri_meta.plot_link IS
  'Loose tc↔ods plot map. No FK. Re-seed / UPDATE freely when village/plot names change.';

COMMENT ON COLUMN agri_meta.plot_link.status IS
  'active | provisional | deprecated — provisional means shared demo metrics OK';
