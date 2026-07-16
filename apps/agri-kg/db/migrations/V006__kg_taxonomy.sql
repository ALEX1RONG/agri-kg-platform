-- Purpose: knowledge-graph taxonomy — folder tree, tasks, stage links.
-- Module: apps.agri_kg.db.migrations
-- Public: ods.kg_node, ods.mgmt_task, ods.stage_link

CREATE TABLE IF NOT EXISTS ods.kg_node (
    node_id     VARCHAR(64) PRIMARY KEY,
    parent_id   VARCHAR(64) REFERENCES ods.kg_node (node_id),
    node_type   VARCHAR(24) NOT NULL
        CHECK (node_type IN (
            'crop', 'use', 'mgmt_stage', 'moisture_branch', 'moisture_stage'
        )),
    node_code   VARCHAR(32),
    node_name   VARCHAR(128) NOT NULL,
    folder_path VARCHAR(256),
    sort_order  INT NOT NULL DEFAULT 0,
    meta        JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_kg_node_parent ON ods.kg_node (parent_id, sort_order);
CREATE INDEX IF NOT EXISTS idx_kg_node_type ON ods.kg_node (node_type);

CREATE TABLE IF NOT EXISTS ods.mgmt_task (
    task_id         VARCHAR(64) PRIMARY KEY,
    use_code        VARCHAR(16) NOT NULL,
    stage_code      VARCHAR(8) NOT NULL,
    task_name       VARCHAR(128) NOT NULL,
    time_window     VARCHAR(128),
    execution_std   TEXT,
    defense_purpose TEXT,
    sort_order      INT NOT NULL DEFAULT 0,
    meta            JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_mgmt_task_use_stage
    ON ods.mgmt_task (use_code, stage_code, sort_order);

CREATE TABLE IF NOT EXISTS ods.stage_link (
    link_id             VARCHAR(64) PRIMARY KEY,
    use_code            VARCHAR(16) NOT NULL DEFAULT 'GRAIN',
    mgmt_stage_code     VARCHAR(8) NOT NULL,
    moisture_stage_code VARCHAR(8) NOT NULL,
    link_note           VARCHAR(256),
    UNIQUE (use_code, moisture_stage_code)
);

CREATE INDEX IF NOT EXISTS idx_stage_link_mgmt
    ON ods.stage_link (use_code, mgmt_stage_code);

COMMENT ON TABLE ods.kg_node IS 'Obsidian-aligned knowledge tree: crop → use → S0-S5 → moisture stage';
COMMENT ON TABLE ods.mgmt_task IS 'Defensive field tasks under a use+mgmt stage';
COMMENT ON TABLE ods.stage_link IS 'Ownership: moisture stage VE-R6 belongs to one S-stage per use';
