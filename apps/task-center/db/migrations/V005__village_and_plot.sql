-- Purpose: village + plot hierarchy under project (德龄山 → 村 → 地块).
-- Module: apps.task-center.db
-- Public: V005__village_and_plot

CREATE TABLE IF NOT EXISTS tc.village (
    id           TEXT PRIMARY KEY,
    project_id   TEXT NOT NULL REFERENCES tc.project (id) ON DELETE CASCADE,
    code         TEXT NOT NULL,
    title        TEXT NOT NULL,
    summary      TEXT NOT NULL DEFAULT '',
    sort_ord     INT NOT NULL DEFAULT 0,
    meta         JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at   TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT uq_tc_village_project_code UNIQUE (project_id, code)
);

CREATE INDEX IF NOT EXISTS idx_tc_village_project
    ON tc.village (project_id, sort_ord);

COMMENT ON TABLE tc.village IS '项目下村级分组（演示可用 1村…4村）';

CREATE TABLE IF NOT EXISTS tc.plot (
    id           TEXT PRIMARY KEY,
    village_id   TEXT NOT NULL REFERENCES tc.village (id) ON DELETE CASCADE,
    code         TEXT NOT NULL,
    title        TEXT NOT NULL,
    sort_ord     INT NOT NULL DEFAULT 0,
    meta         JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at   TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT uq_tc_plot_village_code UNIQUE (village_id, code)
);

CREATE INDEX IF NOT EXISTS idx_tc_plot_village
    ON tc.plot (village_id, sort_ord);

COMMENT ON TABLE tc.plot IS '村内作业地块；任务落到地块粒度';

ALTER TABLE tc.task
    ADD COLUMN IF NOT EXISTS village_id TEXT REFERENCES tc.village (id);

ALTER TABLE tc.task
    ADD COLUMN IF NOT EXISTS plot_id TEXT REFERENCES tc.plot (id);

CREATE INDEX IF NOT EXISTS idx_tc_task_village_nature
    ON tc.task (village_id, nature_id, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_tc_task_plot
    ON tc.task (plot_id);

COMMENT ON COLUMN tc.task.village_id IS '所属村';
COMMENT ON COLUMN tc.task.plot_id IS '所属地块';
COMMENT ON COLUMN tc.task.area_name IS '地块展示名（与 plot.title 对齐，便于列表直读）';
