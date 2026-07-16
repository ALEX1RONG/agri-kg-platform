-- Purpose: Task Center flow templates + run instances (demo closed loop).
-- Module: apps.task-center.db
-- Public: schema flow_*

CREATE SCHEMA IF NOT EXISTS flow_meta;
CREATE SCHEMA IF NOT EXISTS flow;

CREATE TABLE IF NOT EXISTS flow_meta.schema_migrations (
    version     VARCHAR(64) PRIMARY KEY,
    description TEXT NOT NULL DEFAULT '',
    applied_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS flow_meta.seed_migrations (
    version     VARCHAR(64) PRIMARY KEY,
    description TEXT NOT NULL DEFAULT '',
    applied_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- agri_work | ai_remark | drone_patrol — same engine, different templates
CREATE TABLE IF NOT EXISTS flow.template (
    id          TEXT PRIMARY KEY,
    code        TEXT NOT NULL UNIQUE,
    title       TEXT NOT NULL,
    kind        TEXT NOT NULL
        CHECK (kind IN ('agri_work', 'ai_remark', 'drone_patrol')),
    summary     TEXT NOT NULL DEFAULT '',
    sort_ord    INT NOT NULL DEFAULT 0,
    meta        JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS flow.node_def (
    id            TEXT PRIMARY KEY,
    template_id   TEXT NOT NULL REFERENCES flow.template (id) ON DELETE CASCADE,
    node_key      TEXT NOT NULL,
    title         TEXT NOT NULL,
    node_type     TEXT NOT NULL
        CHECK (node_type IN (
            'trigger', 'sense', 'remark', 'decide',
            'task', 'do', 'verify', 'close'
        )),
    sort_ord      INT NOT NULL DEFAULT 0,
    config        JSONB NOT NULL DEFAULT '{}'::jsonb,
    CONSTRAINT uq_flow_node_def UNIQUE (template_id, node_key)
);

CREATE TABLE IF NOT EXISTS flow.edge_def (
    id            TEXT PRIMARY KEY,
    template_id   TEXT NOT NULL REFERENCES flow.template (id) ON DELETE CASCADE,
    from_key      TEXT NOT NULL,
    to_key        TEXT NOT NULL,
    label         TEXT NOT NULL DEFAULT '',
    CONSTRAINT uq_flow_edge_def UNIQUE (template_id, from_key, to_key)
);

CREATE INDEX IF NOT EXISTS idx_flow_node_def_tpl
    ON flow.node_def (template_id, sort_ord);
CREATE INDEX IF NOT EXISTS idx_flow_edge_def_tpl
    ON flow.edge_def (template_id);

-- One generated task = one run (instance of a template)
CREATE TABLE IF NOT EXISTS flow.run (
    id              TEXT PRIMARY KEY,
    template_id     TEXT NOT NULL REFERENCES flow.template (id),
    kind            TEXT NOT NULL
        CHECK (kind IN ('agri_work', 'ai_remark', 'drone_patrol')),
    title           TEXT NOT NULL,
    status          TEXT NOT NULL DEFAULT 'running'
        CHECK (status IN ('pending', 'running', 'done', 'failed', 'cancelled')),
    area_name       TEXT NOT NULL DEFAULT '',
    subject         TEXT NOT NULL DEFAULT '',
    priority        TEXT NOT NULL DEFAULT 'normal'
        CHECK (priority IN ('low', 'normal', 'high')),
    summary         TEXT NOT NULL DEFAULT '',
    meta            JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at      TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_flow_run_created
    ON flow.run (created_at DESC);
CREATE INDEX IF NOT EXISTS idx_flow_run_kind_status
    ON flow.run (kind, status);

CREATE TABLE IF NOT EXISTS flow.run_node (
    id            TEXT PRIMARY KEY,
    run_id        TEXT NOT NULL REFERENCES flow.run (id) ON DELETE CASCADE,
    node_key      TEXT NOT NULL,
    title         TEXT NOT NULL,
    node_type     TEXT NOT NULL,
    sort_ord      INT NOT NULL DEFAULT 0,
    status        TEXT NOT NULL DEFAULT 'pending'
        CHECK (status IN ('pending', 'running', 'ok', 'fail', 'skip')),
    summary       TEXT NOT NULL DEFAULT '',
    output        JSONB NOT NULL DEFAULT '{}'::jsonb,
    started_at    TIMESTAMPTZ,
    finished_at   TIMESTAMPTZ,
    CONSTRAINT uq_flow_run_node UNIQUE (run_id, node_key)
);

CREATE INDEX IF NOT EXISTS idx_flow_run_node_run
    ON flow.run_node (run_id, sort_ord);

COMMENT ON TABLE flow.run IS 'Task instance — each generated task is one flow run';
COMMENT ON TABLE flow.run_node IS 'Per-task node status for visual workflow';
