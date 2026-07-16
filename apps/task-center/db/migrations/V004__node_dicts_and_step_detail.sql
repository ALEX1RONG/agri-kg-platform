-- Purpose: sync PG dictionaries for flow node types / statuses + step config snapshot.
-- Module: apps.task-center.db
-- Public: V004__node_dicts_and_step_detail
--
-- Aligns DB with the flowchart detail model used by the UI:
--   dictionaries drive labels/blurbs; steps hold evidence + config snapshot.

-- ---------------------------------------------------------------------------
-- Dictionaries
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS tc.node_type (
    id          TEXT PRIMARY KEY,
    title       TEXT NOT NULL,
    short_code  TEXT NOT NULL DEFAULT '',
    blurb       TEXT NOT NULL DEFAULT '',
    sort_ord    INT NOT NULL DEFAULT 0
);

COMMENT ON TABLE tc.node_type IS
    '流程节点类型字典：trigger/sense/remark/decide/task/do/verify/close';

CREATE TABLE IF NOT EXISTS tc.step_status (
    id           TEXT PRIMARY KEY,
    title        TEXT NOT NULL,
    blurb        TEXT NOT NULL DEFAULT '',
    color_token  TEXT NOT NULL DEFAULT '',
    sort_ord     INT NOT NULL DEFAULT 0
);

COMMENT ON TABLE tc.step_status IS
    '流程步骤执行状态字典：pending/running/ok/fail/skip';

CREATE TABLE IF NOT EXISTS tc.task_status (
    id           TEXT PRIMARY KEY,
    title        TEXT NOT NULL,
    blurb        TEXT NOT NULL DEFAULT '',
    sort_ord     INT NOT NULL DEFAULT 0
);

COMMENT ON TABLE tc.task_status IS
    '任务主表状态字典：pending/running/done/failed/cancelled';

INSERT INTO tc.node_type (id, title, short_code, blurb, sort_ord) VALUES
  ('trigger', '触发', 'TRIG', '计划、阈值或人工入口，启动本条流水线。', 10),
  ('sense',   '感知', 'SENS', '拉取传感器 / 设备 / 航线等上下文数据。', 20),
  ('remark',  '解读', 'RMK',  '填空框或模型研判，产出可读结论。', 30),
  ('decide',  '决策', 'DEC',  '是否升级、开单或仅归档。', 40),
  ('task',    '开单', 'TASK', '生成可执行工单并下发。', 50),
  ('do',      '执行', 'DO',   '田间 / 飞控 / 班组实际作业。', 60),
  ('verify',  '验收', 'VFY',  '回传凭证、完整性与合规校验。', 70),
  ('close',   '归档', 'CLS',  '关闭任务并写入结果库。', 80)
ON CONFLICT (id) DO UPDATE SET
  title = EXCLUDED.title,
  short_code = EXCLUDED.short_code,
  blurb = EXCLUDED.blurb,
  sort_ord = EXCLUDED.sort_ord;

INSERT INTO tc.step_status (id, title, blurb, color_token, sort_ord) VALUES
  ('pending', '待执行', '尚未进入该节点。', '#6a7d90', 10),
  ('running', '进行中', '节点正在执行。', '#5eb0ff', 20),
  ('ok',      '已完成', '节点成功完成。', '#3dbea3', 30),
  ('fail',    '失败',   '节点执行失败。', '#f07178', 40),
  ('skip',    '已跳过', '因上游失败或分支未命中而跳过。', '#8b9aab', 50)
ON CONFLICT (id) DO UPDATE SET
  title = EXCLUDED.title,
  blurb = EXCLUDED.blurb,
  color_token = EXCLUDED.color_token,
  sort_ord = EXCLUDED.sort_ord;

INSERT INTO tc.task_status (id, title, blurb, sort_ord) VALUES
  ('pending',   '待开始', '已建单，等待调度或触发。', 10),
  ('running',   '进行中', '流程执行中。', 20),
  ('done',      '已完成', '任务闭环结束。', 30),
  ('failed',    '已失败', '执行失败，需补救或关闭。', 40),
  ('cancelled', '已取消', '人工取消，不再执行。', 50)
ON CONFLICT (id) DO UPDATE SET
  title = EXCLUDED.title,
  blurb = EXCLUDED.blurb,
  sort_ord = EXCLUDED.sort_ord;

-- ---------------------------------------------------------------------------
-- Drop inline CHECK constraints, attach FKs to dictionaries
-- ---------------------------------------------------------------------------
ALTER TABLE tc.workflow_node_def
    DROP CONSTRAINT IF EXISTS workflow_node_def_node_type_check;
ALTER TABLE tc.workflow_node_def
    DROP CONSTRAINT IF EXISTS tc_workflow_node_def_node_type_check;

ALTER TABLE tc.workflow_step
    DROP CONSTRAINT IF EXISTS workflow_step_node_type_check;
ALTER TABLE tc.workflow_step
    DROP CONSTRAINT IF EXISTS tc_workflow_step_node_type_check;
ALTER TABLE tc.workflow_step
    DROP CONSTRAINT IF EXISTS workflow_step_status_check;
ALTER TABLE tc.workflow_step
    DROP CONSTRAINT IF EXISTS tc_workflow_step_status_check;

ALTER TABLE tc.task
    DROP CONSTRAINT IF EXISTS task_status_check;
ALTER TABLE tc.task
    DROP CONSTRAINT IF EXISTS tc_task_status_check;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint WHERE conname = 'fk_workflow_node_def_node_type'
    ) THEN
        ALTER TABLE tc.workflow_node_def
            ADD CONSTRAINT fk_workflow_node_def_node_type
            FOREIGN KEY (node_type) REFERENCES tc.node_type (id);
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint WHERE conname = 'fk_workflow_step_node_type'
    ) THEN
        ALTER TABLE tc.workflow_step
            ADD CONSTRAINT fk_workflow_step_node_type
            FOREIGN KEY (node_type) REFERENCES tc.node_type (id);
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint WHERE conname = 'fk_workflow_step_status'
    ) THEN
        ALTER TABLE tc.workflow_step
            ADD CONSTRAINT fk_workflow_step_status
            FOREIGN KEY (status) REFERENCES tc.step_status (id);
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint WHERE conname = 'fk_task_status'
    ) THEN
        ALTER TABLE tc.task
            ADD CONSTRAINT fk_task_status
            FOREIGN KEY (status) REFERENCES tc.task_status (id);
    END IF;
END $$;

-- ---------------------------------------------------------------------------
-- Step config snapshot (from blueprint at execution) + detail view
-- ---------------------------------------------------------------------------
ALTER TABLE tc.workflow_step
    ADD COLUMN IF NOT EXISTS config JSONB NOT NULL DEFAULT '{}'::jsonb;

COMMENT ON COLUMN tc.workflow_step.config IS
    '执行时从 workflow_node_def.config 固化的快照（设备/提示词等）';
COMMENT ON COLUMN tc.workflow_step.summary IS '人对节点结果的可读摘要';
COMMENT ON COLUMN tc.workflow_step.output IS '结构化证据（工单号、图数、错误码等）';

UPDATE tc.workflow_step s
SET config = nd.config
FROM tc.workflow_run r,
     tc.workflow_node_def nd
WHERE s.run_id = r.id
  AND nd.template_id = r.template_id
  AND nd.node_key = s.node_key
  AND s.config = '{}'::jsonb;

CREATE OR REPLACE VIEW tc.v_workflow_step_detail AS
SELECT
    s.id,
    s.run_id,
    s.node_key,
    s.title,
    s.node_type,
    nt.title       AS node_type_title,
    nt.short_code  AS node_type_short,
    nt.blurb       AS node_type_blurb,
    s.sort_ord,
    s.status,
    ss.title       AS status_title,
    ss.blurb       AS status_blurb,
    ss.color_token AS status_color,
    s.summary,
    s.output,
    s.config,
    s.started_at,
    s.finished_at
FROM tc.workflow_step s
JOIN tc.node_type nt ON nt.id = s.node_type
JOIN tc.step_status ss ON ss.id = s.status;

COMMENT ON VIEW tc.v_workflow_step_detail IS
    '流程图节点详情只读视图：步骤 + 类型字典 + 状态字典';
