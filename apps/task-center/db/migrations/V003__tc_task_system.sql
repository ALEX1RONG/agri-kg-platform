-- Purpose: Task Center as a real TMS — layered tc schema (not a flat flow dump).
-- Module: apps.task-center.db
-- Public: V003__tc_task_system
--
-- Layers (top → bottom):
--   1) Catalog:     project
--   2) Dictionaries: task_nature / workflow_kind / trigger_source
--   3) Blueprints:  workflow_template + node/edge defs
--   4) Work items:  task  (what managers track)
--   5) Execution:   workflow_run + workflow_step  (how a template executed)
--   6) Audit:       task_event
--
-- Legacy `flow.*` demo tables are retired after this migration.

CREATE SCHEMA IF NOT EXISTS tc;

-- ---------------------------------------------------------------------------
-- 1) Project catalog
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS tc.project (
    id           TEXT PRIMARY KEY,
    code         TEXT NOT NULL UNIQUE,
    title        TEXT NOT NULL,
    summary      TEXT NOT NULL DEFAULT '',
    region       TEXT NOT NULL DEFAULT '',
    status       TEXT NOT NULL DEFAULT 'active'
        CHECK (status IN ('active', 'archived')),
    sort_ord     INT NOT NULL DEFAULT 0,
    meta         JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at   TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at   TIMESTAMPTZ NOT NULL DEFAULT now()
);

COMMENT ON TABLE tc.project IS '经营/示范项目边界；任务全部归属项目';

-- ---------------------------------------------------------------------------
-- 2) Dictionaries (stable codes — UI + API join these, do not free-text)
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS tc.task_nature (
    id         TEXT PRIMARY KEY,
    title      TEXT NOT NULL,
    blurb      TEXT NOT NULL DEFAULT '',
    sort_ord   INT NOT NULL DEFAULT 0
);

COMMENT ON TABLE tc.task_nature IS '任务性质：常规(routine) / 预防(preventive) / 应急(emergency)';

CREATE TABLE IF NOT EXISTS tc.workflow_kind (
    id         TEXT PRIMARY KEY,
    title      TEXT NOT NULL,
    blurb      TEXT NOT NULL DEFAULT '',
    sort_ord   INT NOT NULL DEFAULT 0
);

COMMENT ON TABLE tc.workflow_kind IS '流程种类（流水线类型）：农事工单 / AI解读 / 无人机巡检';

CREATE TABLE IF NOT EXISTS tc.trigger_source (
    id         TEXT PRIMARY KEY,
    title      TEXT NOT NULL,
    blurb      TEXT NOT NULL DEFAULT '',
    sort_ord   INT NOT NULL DEFAULT 0
);

COMMENT ON TABLE tc.trigger_source IS '任务是怎么来的：计划 / 阈值 / 人工 / 灾情';

-- Seed dictionaries (idempotent)
INSERT INTO tc.task_nature (id, title, blurb, sort_ord) VALUES
  ('routine',     '常规性任务', '到时间必须做 — 计划窗口、日批、例行巡检。', 10),
  ('preventive',  '预防性任务', '有苗头就生成 — 阈值告警、研判升级、提前干预。', 20),
  ('emergency',   '应急性任务', '灾后补救 — 中断重做、雨后排涝、紧急田管。', 30)
ON CONFLICT (id) DO UPDATE SET
  title = EXCLUDED.title, blurb = EXCLUDED.blurb, sort_ord = EXCLUDED.sort_ord;

INSERT INTO tc.workflow_kind (id, title, blurb, sort_ord) VALUES
  ('agri_work',    '农事工单',   '田管执行类流水线：研判 → 开单 → 执行 → 验收。', 10),
  ('ai_remark',    'AI 解读',    '设备研判类流水线：感知 → 填空框解读 → 决策归档。', 20),
  ('drone_patrol', '无人机巡检', '巡检执行类流水线：计划 → 航线 → 飞控 → 回传。', 30)
ON CONFLICT (id) DO UPDATE SET
  title = EXCLUDED.title, blurb = EXCLUDED.blurb, sort_ord = EXCLUDED.sort_ord;

INSERT INTO tc.trigger_source (id, title, blurb, sort_ord) VALUES
  ('schedule',  '计划触发', '到点/cron/班次窗口触发。', 10),
  ('threshold', '阈值触发', '传感器/模型越过阈值自动生成。', 20),
  ('manual',    '人工发起', '值班或管理员手工建单。', 30),
  ('disaster',  '灾情触发', '灾后应急通道开单。', 40)
ON CONFLICT (id) DO UPDATE SET
  title = EXCLUDED.title, blurb = EXCLUDED.blurb, sort_ord = EXCLUDED.sort_ord;

-- ---------------------------------------------------------------------------
-- 3) Workflow blueprints (versionable process definitions)
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS tc.workflow_template (
    id            TEXT PRIMARY KEY,
    code          TEXT NOT NULL UNIQUE,
    title         TEXT NOT NULL,
    kind_id       TEXT NOT NULL REFERENCES tc.workflow_kind (id),
    summary       TEXT NOT NULL DEFAULT '',
    version       INT NOT NULL DEFAULT 1,
    is_active     BOOLEAN NOT NULL DEFAULT TRUE,
    sort_ord      INT NOT NULL DEFAULT 0,
    meta          JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at    TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at    TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_tc_workflow_template_kind
    ON tc.workflow_template (kind_id, is_active);

CREATE TABLE IF NOT EXISTS tc.workflow_node_def (
    id            TEXT PRIMARY KEY,
    template_id   TEXT NOT NULL REFERENCES tc.workflow_template (id) ON DELETE CASCADE,
    node_key      TEXT NOT NULL,
    title         TEXT NOT NULL,
    node_type     TEXT NOT NULL
        CHECK (node_type IN (
            'trigger', 'sense', 'remark', 'decide',
            'task', 'do', 'verify', 'close'
        )),
    sort_ord      INT NOT NULL DEFAULT 0,
    config        JSONB NOT NULL DEFAULT '{}'::jsonb,
    CONSTRAINT uq_tc_workflow_node UNIQUE (template_id, node_key)
);

CREATE TABLE IF NOT EXISTS tc.workflow_edge_def (
    id            TEXT PRIMARY KEY,
    template_id   TEXT NOT NULL REFERENCES tc.workflow_template (id) ON DELETE CASCADE,
    from_key      TEXT NOT NULL,
    to_key        TEXT NOT NULL,
    label         TEXT NOT NULL DEFAULT '',
    CONSTRAINT uq_tc_workflow_edge UNIQUE (template_id, from_key, to_key)
);

CREATE INDEX IF NOT EXISTS idx_tc_workflow_node_tpl
    ON tc.workflow_node_def (template_id, sort_ord);
CREATE INDEX IF NOT EXISTS idx_tc_workflow_edge_tpl
    ON tc.workflow_edge_def (template_id);

COMMENT ON TABLE tc.workflow_template IS '可复用流程蓝图；任务执行时按其生成 run/step';

-- ---------------------------------------------------------------------------
-- 4) Task = work item managers see and track
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS tc.task (
    id                  TEXT PRIMARY KEY,
    project_id          TEXT NOT NULL REFERENCES tc.project (id),
    nature_id           TEXT NOT NULL REFERENCES tc.task_nature (id),
    kind_id             TEXT NOT NULL REFERENCES tc.workflow_kind (id),
    template_id         TEXT NOT NULL REFERENCES tc.workflow_template (id),
    trigger_source_id   TEXT NOT NULL REFERENCES tc.trigger_source (id),
    title               TEXT NOT NULL,
    summary             TEXT NOT NULL DEFAULT '',
    status              TEXT NOT NULL DEFAULT 'pending'
        CHECK (status IN ('pending', 'running', 'done', 'failed', 'cancelled')),
    priority            TEXT NOT NULL DEFAULT 'normal'
        CHECK (priority IN ('low', 'normal', 'high', 'urgent')),
    area_name           TEXT NOT NULL DEFAULT '',
    subject             TEXT NOT NULL DEFAULT '',
    assignee_label      TEXT NOT NULL DEFAULT '',
    planned_at          TIMESTAMPTZ,
    due_at              TIMESTAMPTZ,
    started_at          TIMESTAMPTZ,
    closed_at           TIMESTAMPTZ,
    meta                JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at          TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_tc_task_project_nature
    ON tc.task (project_id, nature_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_tc_task_status
    ON tc.task (status, updated_at DESC);
CREATE INDEX IF NOT EXISTS idx_tc_task_kind
    ON tc.task (kind_id);

COMMENT ON TABLE tc.task IS '任务主表：性质 × 项目 × 优先级/期限/责任；与流程执行分离';
COMMENT ON COLUMN tc.task.nature_id IS '常规/预防/应急 — 任务为什么存在';
COMMENT ON COLUMN tc.task.kind_id IS '走哪类流水线（农事/解读/巡检）';
COMMENT ON COLUMN tc.task.trigger_source_id IS '任务生成来源';

-- ---------------------------------------------------------------------------
-- 5) Execution — one primary run per task in demo (UNIQUE task_id)
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS tc.workflow_run (
    id            TEXT PRIMARY KEY,
    task_id       TEXT NOT NULL UNIQUE REFERENCES tc.task (id) ON DELETE CASCADE,
    template_id   TEXT NOT NULL REFERENCES tc.workflow_template (id),
    status        TEXT NOT NULL DEFAULT 'pending'
        CHECK (status IN ('pending', 'running', 'done', 'failed', 'cancelled')),
    started_at    TIMESTAMPTZ,
    finished_at   TIMESTAMPTZ,
    meta          JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at    TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_tc_workflow_run_status
    ON tc.workflow_run (status, started_at DESC);

CREATE TABLE IF NOT EXISTS tc.workflow_step (
    id            TEXT PRIMARY KEY,
    run_id        TEXT NOT NULL REFERENCES tc.workflow_run (id) ON DELETE CASCADE,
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
    CONSTRAINT uq_tc_workflow_step UNIQUE (run_id, node_key)
);

CREATE INDEX IF NOT EXISTS idx_tc_workflow_step_run
    ON tc.workflow_step (run_id, sort_ord);

COMMENT ON TABLE tc.workflow_run IS '一次流程执行实例；当前演示与 task 1:1';
COMMENT ON TABLE tc.workflow_step IS '执行过程中的节点状态（流程图可视化）';

-- ---------------------------------------------------------------------------
-- 6) Light audit trail
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS tc.task_event (
    id            BIGSERIAL PRIMARY KEY,
    task_id       TEXT NOT NULL REFERENCES tc.task (id) ON DELETE CASCADE,
    event_type    TEXT NOT NULL
        CHECK (event_type IN (
            'created', 'status_changed', 'assigned', 'note', 'run_started', 'run_finished'
        )),
    from_status   TEXT,
    to_status     TEXT,
    message       TEXT NOT NULL DEFAULT '',
    actor_label   TEXT NOT NULL DEFAULT 'system',
    payload       JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at    TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_tc_task_event_task
    ON tc.task_event (task_id, created_at DESC);

COMMENT ON TABLE tc.task_event IS '任务状态/关键备注流水，便于回溯';

-- ---------------------------------------------------------------------------
-- Retire legacy flat `flow.*` demo tables (ledger stays in flow_meta)
-- ---------------------------------------------------------------------------
DROP TABLE IF EXISTS flow.run_node CASCADE;
DROP TABLE IF EXISTS flow.run CASCADE;
DROP TABLE IF EXISTS flow.edge_def CASCADE;
DROP TABLE IF EXISTS flow.node_def CASCADE;
DROP TABLE IF EXISTS flow.template CASCADE;
DROP TABLE IF EXISTS flow.project CASCADE;
