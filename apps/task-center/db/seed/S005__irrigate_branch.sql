-- Purpose: irrigate decide fork (是→开单 / 否→直接归档) + demo 「否」path run.
-- Module: apps.task-center.db
-- Public: S005__irrigate_branch

-- Blueprint: second outbound edge from decide
INSERT INTO tc.workflow_edge_def (id, template_id, from_key, to_key, label)
VALUES ('e_irr_no', 'tpl_agri_irrigate', 'decide', 'close', '否')
ON CONFLICT (template_id, from_key, to_key) DO UPDATE SET label = EXCLUDED.label;

UPDATE tc.workflow_template
SET summary = 'Sense→Remark→Decide⇢[是]工单执行⇢验收关闭 / [否]直接归档。支持决策分支。',
    updated_at = now()
WHERE id = 'tpl_agri_irrigate';

-- Optional: mark pest close edge for clarity (still single arm for now)
UPDATE tc.workflow_edge_def
SET label = '否升级'
WHERE id = 'e_pest_4';

-- Demo run that took the 「否」branch (skip task/do/verify)
INSERT INTO tc.task (
  id, project_id, nature_id, kind_id, template_id, trigger_source_id,
  title, summary, status, priority, area_name, subject, assignee_label,
  planned_at, started_at, closed_at, created_at, updated_at
)
SELECT
  'run_irr_no_03', 'proj_deling', 'routine', 'agri_work', 'tpl_agri_irrigate', 'threshold',
  '西台 · 墒情尚可（决定不开单）',
  '决策分支走「否」：跳过开单/执行/验收，直接归档。',
  'done', 'low', '西台田', 'Soil_sensor / SOIL-09', '研判值班',
  now() - interval '8 hours', now() - interval '8 hours', now() - interval '7 hours',
  now() - interval '8 hours', now() - interval '7 hours'
WHERE NOT EXISTS (SELECT 1 FROM tc.task WHERE id = 'run_irr_no_03');

INSERT INTO tc.workflow_run (id, task_id, template_id, status, started_at, finished_at)
SELECT
  'wr_run_irr_no_03', 'run_irr_no_03', 'tpl_agri_irrigate', 'done',
  now() - interval '8 hours', now() - interval '7 hours'
WHERE EXISTS (SELECT 1 FROM tc.task WHERE id = 'run_irr_no_03')
  AND NOT EXISTS (SELECT 1 FROM tc.workflow_run WHERE id = 'wr_run_irr_no_03');

INSERT INTO tc.workflow_step (
  id, run_id, node_key, title, node_type, sort_ord, status, summary, config, started_at, finished_at
)
SELECT * FROM (VALUES
  ('rn_ino_t', 'wr_run_irr_no_03', 'trigger', '墒情阈值触发', 'trigger', 10, 'ok',
   '观察窗触发', '{}'::jsonb, now()-interval '8 hours', now()-interval '8 hours'),
  ('rn_ino_s', 'wr_run_irr_no_03', 'sense', '土壤/气象摘要', 'sense', 20, 'ok',
   '24h 土湿均 27.4%', '{"device_type":"Soil_sensor"}'::jsonb,
   now()-interval '8 hours', now()-interval '7 hours 50 min'),
  ('rn_ino_r', 'wr_run_irr_no_03', 'remark', '墒情填空解读', 'remark', 30, 'ok',
   '墒情尚可，暂无水分胁迫', '{"prompt_slug":"soil_sensor_fill"}'::jsonb,
   now()-interval '7 hours 50 min', now()-interval '7 hours 40 min'),
  ('rn_ino_d', 'wr_run_irr_no_03', 'decide', '是否开灌溉工单', 'decide', 40, 'ok',
   '否 · 仅观察归档', '{}'::jsonb,
   now()-interval '7 hours 40 min', now()-interval '7 hours 35 min'),
  ('rn_ino_k', 'wr_run_irr_no_03', 'task', '生成农事工单', 'task', 50, 'skip',
   '决策「否」· 未开单', '{"task_type":"irrigate"}'::jsonb, NULL, NULL),
  ('rn_ino_o', 'wr_run_irr_no_03', 'do', '田管执行', 'do', 60, 'skip',
   '分支未命中', '{}'::jsonb, NULL, NULL),
  ('rn_ino_v', 'wr_run_irr_no_03', 'verify', '回写完成凭证', 'verify', 70, 'skip',
   '分支未命中', '{}'::jsonb, NULL, NULL),
  ('rn_ino_c', 'wr_run_irr_no_03', 'close', '关闭工单', 'close', 80, 'ok',
   '经「否」支路归档', '{}'::jsonb,
   now()-interval '7 hours 35 min', now()-interval '7 hours')
) AS v(id, run_id, node_key, title, node_type, sort_ord, status, summary, config, started_at, finished_at)
WHERE EXISTS (SELECT 1 FROM tc.workflow_run WHERE id = 'wr_run_irr_no_03')
  AND NOT EXISTS (SELECT 1 FROM tc.workflow_step WHERE run_id = 'wr_run_irr_no_03');

INSERT INTO tc.task_event (task_id, event_type, to_status, message)
SELECT 'run_irr_no_03', 'created', 'pending', '阈值观察单入库'
WHERE EXISTS (SELECT 1 FROM tc.task WHERE id = 'run_irr_no_03')
  AND NOT EXISTS (
    SELECT 1 FROM tc.task_event WHERE task_id = 'run_irr_no_03' AND event_type = 'created'
  );

INSERT INTO tc.task_event (task_id, event_type, from_status, to_status, message)
SELECT 'run_irr_no_03', 'status_changed', 'running', 'done', '决策走「否」支路归档'
WHERE EXISTS (SELECT 1 FROM tc.task WHERE id = 'run_irr_no_03')
  AND NOT EXISTS (
    SELECT 1 FROM tc.task_event
    WHERE task_id = 'run_irr_no_03' AND message LIKE '%否%支路%'
  );
