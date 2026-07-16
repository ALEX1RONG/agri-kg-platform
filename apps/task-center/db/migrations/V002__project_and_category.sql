-- Purpose: projects + run task_category (routine / preventive / emergency).
-- Module: apps.task-center.db
-- Public: V002__project_and_category

CREATE TABLE IF NOT EXISTS flow.project (
    id          TEXT PRIMARY KEY,
    code        TEXT NOT NULL UNIQUE,
    title       TEXT NOT NULL,
    summary     TEXT NOT NULL DEFAULT '',
    region      TEXT NOT NULL DEFAULT '',
    sort_ord    INT NOT NULL DEFAULT 0,
    meta        JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- routine=常规性 | preventive=预防性 | emergency=应急性
ALTER TABLE flow.run
    ADD COLUMN IF NOT EXISTS project_id TEXT REFERENCES flow.project (id);

ALTER TABLE flow.run
    ADD COLUMN IF NOT EXISTS task_category TEXT NOT NULL DEFAULT 'routine';

-- Backfill-safe: tighten check after column exists
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint WHERE conname = 'flow_run_task_category_check'
    ) THEN
        ALTER TABLE flow.run
            ADD CONSTRAINT flow_run_task_category_check
            CHECK (task_category IN ('routine', 'preventive', 'emergency'));
    END IF;
END $$;

CREATE INDEX IF NOT EXISTS idx_flow_run_project_cat
    ON flow.run (project_id, task_category, created_at DESC);

COMMENT ON COLUMN flow.run.task_category IS
    'routine=到点必做; preventive=有苗头生成; emergency=灾后补救';
