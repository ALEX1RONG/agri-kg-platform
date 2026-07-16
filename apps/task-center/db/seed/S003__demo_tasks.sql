-- Purpose: demo project + templates + tasks + runs on clean tc schema.
-- Module: apps.task-center.db
-- Public: S003__demo_tasks

-- Idempotent demo reload (ledger still applies this file once)
DELETE FROM tc.task_event;
DELETE FROM tc.workflow_step;
DELETE FROM tc.workflow_run;
DELETE FROM tc.task;
DELETE FROM tc.workflow_edge_def;
DELETE FROM tc.workflow_node_def;
DELETE FROM tc.workflow_template;
DELETE FROM tc.project;

-- ========== Project ==========
INSERT INTO tc.project (id, code, title, summary, region, status, sort_ord) VALUES
(
  'proj_deling',
  'deling-shan',
  '德龄山项目',
  '德龄山智慧农业示范基地 · 演示闭环项目（当前唯一可选）。',
  '德龄山示范区',
  'active',
  10
);

-- ========== Workflow templates ==========
INSERT INTO tc.workflow_template (id, code, title, kind_id, summary, version, sort_ord) VALUES
(
  'tpl_ai_pest_remark',
  'ai_pest_remark',
  '虫情 AI 解读日批',
  'ai_remark',
  'Sense→Remark(填空框)→Decide→Close。设备研判闭环。',
  1, 10
),
(
  'tpl_agri_irrigate',
  'agri_irrigate_advice',
  '墒情研判·灌溉农事工单',
  'agri_work',
  'Sense→Remark→Decide⇢[是]工单执行⇢验收关闭 / [否]直接归档。支持决策分支。',
  1, 20
),
(
  'tpl_drone_patrol',
  'drone_field_patrol',
  '田块无人机巡检',
  'drone_patrol',
  'Trigger→Sense→Task→Do→Verify→Close。巡检工单闭环。',
  1, 30
);

INSERT INTO tc.workflow_node_def (id, template_id, node_key, title, node_type, sort_ord, config) VALUES
('n_pest_trigger', 'tpl_ai_pest_remark', 'trigger', '日批触发', 'trigger', 10, '{"cron":"04:00"}'),
('n_pest_sense',   'tpl_ai_pest_remark', 'sense',   '拉取虫情遥测', 'sense', 20, '{"device_type":"Pest_analysis_device"}'),
('n_pest_remark',  'tpl_ai_pest_remark', 'remark',  '填空框解读', 'remark', 30, '{"prompt_slug":"pest_analysis_fill"}'),
('n_pest_decide',  'tpl_ai_pest_remark', 'decide',  '是否升级告警', 'decide', 40, '{}'),
('n_pest_close',   'tpl_ai_pest_remark', 'close',   '归档', 'close', 50, '{}');

INSERT INTO tc.workflow_edge_def (id, template_id, from_key, to_key, label) VALUES
('e_pest_1', 'tpl_ai_pest_remark', 'trigger', 'sense', ''),
('e_pest_2', 'tpl_ai_pest_remark', 'sense', 'remark', ''),
('e_pest_3', 'tpl_ai_pest_remark', 'remark', 'decide', ''),
('e_pest_4', 'tpl_ai_pest_remark', 'decide', 'close', '');

INSERT INTO tc.workflow_node_def (id, template_id, node_key, title, node_type, sort_ord, config) VALUES
('n_irr_trigger', 'tpl_agri_irrigate', 'trigger', '墒情阈值触发', 'trigger', 10, '{}'),
('n_irr_sense',   'tpl_agri_irrigate', 'sense',   '土壤/气象摘要', 'sense', 20, '{"device_type":"Soil_sensor"}'),
('n_irr_remark',  'tpl_agri_irrigate', 'remark',  '墒情填空解读', 'remark', 30, '{"prompt_slug":"soil_sensor_fill"}'),
('n_irr_decide',  'tpl_agri_irrigate', 'decide',  '是否开灌溉工单', 'decide', 40, '{}'),
('n_irr_task',    'tpl_agri_irrigate', 'task',    '生成农事工单', 'task', 50, '{"task_type":"irrigate"}'),
('n_irr_do',      'tpl_agri_irrigate', 'do',      '田管执行', 'do', 60, '{}'),
('n_irr_verify',  'tpl_agri_irrigate', 'verify',  '回写完成凭证', 'verify', 70, '{}'),
('n_irr_close',   'tpl_agri_irrigate', 'close',   '关闭工单', 'close', 80, '{}');

INSERT INTO tc.workflow_edge_def (id, template_id, from_key, to_key, label) VALUES
('e_irr_1', 'tpl_agri_irrigate', 'trigger', 'sense', ''),
('e_irr_2', 'tpl_agri_irrigate', 'sense', 'remark', ''),
('e_irr_3', 'tpl_agri_irrigate', 'remark', 'decide', ''),
('e_irr_4', 'tpl_agri_irrigate', 'decide', 'task', '是'),
('e_irr_no', 'tpl_agri_irrigate', 'decide', 'close', '否'),
('e_irr_5', 'tpl_agri_irrigate', 'task', 'do', ''),
('e_irr_6', 'tpl_agri_irrigate', 'do', 'verify', ''),
('e_irr_7', 'tpl_agri_irrigate', 'verify', 'close', '');

INSERT INTO tc.workflow_node_def (id, template_id, node_key, title, node_type, sort_ord, config) VALUES
('n_dr_trigger', 'tpl_drone_patrol', 'trigger', '巡检计划触发', 'trigger', 10, '{}'),
('n_dr_sense',   'tpl_drone_patrol', 'sense',   '锁定田块航线', 'sense', 20, '{}'),
('n_dr_task',    'tpl_drone_patrol', 'task',    '下发巡检任务', 'task', 30, '{}'),
('n_dr_do',      'tpl_drone_patrol', 'do',      '无人机执行', 'do', 40, '{}'),
('n_dr_verify',  'tpl_drone_patrol', 'verify',  '图像回传校验', 'verify', 50, '{}'),
('n_dr_close',   'tpl_drone_patrol', 'close',   '巡检归档', 'close', 60, '{}');

INSERT INTO tc.workflow_edge_def (id, template_id, from_key, to_key, label) VALUES
('e_dr_1', 'tpl_drone_patrol', 'trigger', 'sense', ''),
('e_dr_2', 'tpl_drone_patrol', 'sense', 'task', ''),
('e_dr_3', 'tpl_drone_patrol', 'task', 'do', ''),
('e_dr_4', 'tpl_drone_patrol', 'do', 'verify', ''),
('e_dr_5', 'tpl_drone_patrol', 'verify', 'close', '');

-- ========== Tasks + runs + steps ==========
-- Helper pattern: task_id stable (URL), run_id = wr_<task_id>

-- 1) routine · ai_remark · done
INSERT INTO tc.task (
  id, project_id, nature_id, kind_id, template_id, trigger_source_id,
  title, summary, status, priority, area_name, subject, assignee_label,
  planned_at, started_at, closed_at, created_at, updated_at
) VALUES (
  'run_pest_done_01', 'proj_deling', 'routine', 'ai_remark', 'tpl_ai_pest_remark', 'schedule',
  '东区虫情板 · 7/14 日批解读',
  '有图可参考；未升级防治工单，已归档。',
  'done', 'normal', '东区A块', 'Pest_analysis_device / CAM-03', '研判值班',
  now() - interval '6 hours', now() - interval '6 hours', now() - interval '5 hours',
  now() - interval '6 hours', now() - interval '5 hours'
);
INSERT INTO tc.workflow_run (id, task_id, template_id, status, started_at, finished_at) VALUES
('wr_run_pest_done_01', 'run_pest_done_01', 'tpl_ai_pest_remark', 'done', now()-interval '6 hours', now()-interval '5 hours');
INSERT INTO tc.workflow_step (id, run_id, node_key, title, node_type, sort_ord, status, summary, started_at, finished_at) VALUES
('rn_pd_t', 'wr_run_pest_done_01', 'trigger', '日批触发', 'trigger', 10, 'ok', '04:00 计划触发', now()-interval '6 hours', now()-interval '6 hours'),
('rn_pd_s', 'wr_run_pest_done_01', 'sense', '拉取虫情遥测', 'sense', 20, 'ok', '5 日摘要 · 有效图 3 张', now()-interval '6 hours', now()-interval '5 hours 50 min'),
('rn_pd_r', 'wr_run_pest_done_01', 'remark', '填空框解读', 'remark', 30, 'ok', '疑似参考清单形态，需人工镜检', now()-interval '5 hours 50 min', now()-interval '5 hours 40 min'),
('rn_pd_d', 'wr_run_pest_done_01', 'decide', '是否升级告警', 'decide', 40, 'ok', '不上报防治 · 仅研判归档', now()-interval '5 hours 40 min', now()-interval '5 hours 35 min'),
('rn_pd_c', 'wr_run_pest_done_01', 'close', '归档', 'close', 50, 'ok', '已写入解读库', now()-interval '5 hours 35 min', now()-interval '5 hours');
INSERT INTO tc.task_event (task_id, event_type, to_status, message) VALUES
('run_pest_done_01', 'created', 'pending', '计划窗口生成'),
('run_pest_done_01', 'run_started', 'running', '流程开始'),
('run_pest_done_01', 'status_changed', 'done', '解读归档完成');

-- 2) preventive · ai_remark · running
INSERT INTO tc.task (
  id, project_id, nature_id, kind_id, template_id, trigger_source_id,
  title, summary, status, priority, area_name, subject, assignee_label,
  planned_at, started_at, created_at, updated_at
) VALUES (
  'run_pest_run_02', 'proj_deling', 'preventive', 'ai_remark', 'tpl_ai_pest_remark', 'manual',
  '西区虫情板 · 今日日批',
  '正在填空框解读中…',
  'running', 'high', '西区B块', 'Pest_analysis_device / CAM-07', '研判值班',
  now() - interval '25 minutes', now() - interval '25 minutes',
  now() - interval '25 minutes', now() - interval '2 minutes'
);
INSERT INTO tc.workflow_run (id, task_id, template_id, status, started_at) VALUES
('wr_run_pest_run_02', 'run_pest_run_02', 'tpl_ai_pest_remark', 'running', now()-interval '25 minutes');
INSERT INTO tc.workflow_step (id, run_id, node_key, title, node_type, sort_ord, status, summary, started_at, finished_at) VALUES
('rn_pr_t', 'wr_run_pest_run_02', 'trigger', '日批触发', 'trigger', 10, 'ok', '手动补跑', now()-interval '25 minutes', now()-interval '25 minutes'),
('rn_pr_s', 'wr_run_pest_run_02', 'sense', '拉取虫情遥测', 'sense', 20, 'ok', '有效图 2 张', now()-interval '24 minutes', now()-interval '20 minutes'),
('rn_pr_r', 'wr_run_pest_run_02', 'remark', '填空框解读', 'remark', 30, 'running', '调用 VL 填空…', now()-interval '19 minutes', NULL),
('rn_pr_d', 'wr_run_pest_run_02', 'decide', '是否升级告警', 'decide', 40, 'pending', '', NULL, NULL),
('rn_pr_c', 'wr_run_pest_run_02', 'close', '归档', 'close', 50, 'pending', '', NULL, NULL);

-- 3) preventive · agri_work · running
INSERT INTO tc.task (
  id, project_id, nature_id, kind_id, template_id, trigger_source_id,
  title, summary, status, priority, area_name, subject, assignee_label,
  planned_at, started_at, due_at, created_at, updated_at
) VALUES (
  'run_irr_run_01', 'proj_deling', 'preventive', 'agri_work', 'tpl_agri_irrigate', 'threshold',
  '南坡 · 体积含水偏低灌溉工单',
  '工单已下发，田管执行中。',
  'running', 'high', '南坡3号', 'Soil_sensor / SOIL-12', '田管一组',
  now() - interval '3 hours', now() - interval '3 hours', now() + interval '6 hours',
  now() - interval '3 hours', now() - interval '40 minutes'
);
INSERT INTO tc.workflow_run (id, task_id, template_id, status, started_at) VALUES
('wr_run_irr_run_01', 'run_irr_run_01', 'tpl_agri_irrigate', 'running', now()-interval '3 hours');
INSERT INTO tc.workflow_step (id, run_id, node_key, title, node_type, sort_ord, status, summary, started_at, finished_at) VALUES
('rn_ir_t', 'wr_run_irr_run_01', 'trigger', '墒情阈值触发', 'trigger', 10, 'ok', '含水率均值 < 阈值', now()-interval '3 hours', now()-interval '3 hours'),
('rn_ir_s', 'wr_run_irr_run_01', 'sense', '土壤/气象摘要', 'sense', 20, 'ok', '24h 土湿均 18.2%', now()-interval '3 hours', now()-interval '2 hours 50 min'),
('rn_ir_r', 'wr_run_irr_run_01', 'remark', '墒情填空解读', 'remark', 30, 'ok', '或许墒情偏干迹象（演示）', now()-interval '2 hours 50 min', now()-interval '2 hours 40 min'),
('rn_ir_d', 'wr_run_irr_run_01', 'decide', '是否开灌溉工单', 'decide', 40, 'ok', '开单 · 建议浅灌一次', now()-interval '2 hours 40 min', now()-interval '2 hours 35 min'),
('rn_ir_k', 'wr_run_irr_run_01', 'task', '生成农事工单', 'task', 50, 'ok', 'WO-20260715-031', now()-interval '2 hours 35 min', now()-interval '2 hours 30 min'),
('rn_ir_o', 'wr_run_irr_run_01', 'do', '田管执行', 'do', 60, 'running', '田间人员已接单', now()-interval '2 hours', NULL),
('rn_ir_v', 'wr_run_irr_run_01', 'verify', '回写完成凭证', 'verify', 70, 'pending', '', NULL, NULL),
('rn_ir_c', 'wr_run_irr_run_01', 'close', '关闭工单', 'close', 80, 'pending', '', NULL, NULL);

-- 4) routine · agri_work · pending
INSERT INTO tc.task (
  id, project_id, nature_id, kind_id, template_id, trigger_source_id,
  title, summary, status, priority, area_name, subject, assignee_label,
  planned_at, created_at, updated_at
) VALUES (
  'run_irr_pend_02', 'proj_deling', 'routine', 'agri_work', 'tpl_agri_irrigate', 'schedule',
  '北洼 · 墒情观察单（待触发下游）',
  '已入库，等待调度窗口。',
  'pending', 'low', '北洼2号', 'Soil_sensor / SOIL-05', '田管二组',
  now() + interval '2 hours', now() - interval '50 minutes', now() - interval '50 minutes'
);
INSERT INTO tc.workflow_run (id, task_id, template_id, status) VALUES
('wr_run_irr_pend_02', 'run_irr_pend_02', 'tpl_agri_irrigate', 'pending');
INSERT INTO tc.workflow_step (id, run_id, node_key, title, node_type, sort_ord, status, summary) VALUES
('rn_ip_t', 'wr_run_irr_pend_02', 'trigger', '墒情阈值触发', 'trigger', 10, 'pending', ''),
('rn_ip_s', 'wr_run_irr_pend_02', 'sense', '土壤/气象摘要', 'sense', 20, 'pending', ''),
('rn_ip_r', 'wr_run_irr_pend_02', 'remark', '墒情填空解读', 'remark', 30, 'pending', ''),
('rn_ip_d', 'wr_run_irr_pend_02', 'decide', '是否开灌溉工单', 'decide', 40, 'pending', ''),
('rn_ip_k', 'wr_run_irr_pend_02', 'task', '生成农事工单', 'task', 50, 'pending', ''),
('rn_ip_o', 'wr_run_irr_pend_02', 'do', '田管执行', 'do', 60, 'pending', ''),
('rn_ip_v', 'wr_run_irr_pend_02', 'verify', '回写完成凭证', 'verify', 70, 'pending', ''),
('rn_ip_c', 'wr_run_irr_pend_02', 'close', '关闭工单', 'close', 80, 'pending', '');
INSERT INTO tc.task_event (task_id, event_type, to_status, message) VALUES
('run_irr_pend_02', 'created', 'pending', '班次计划入库');

-- 5) routine · drone · done
INSERT INTO tc.task (
  id, project_id, nature_id, kind_id, template_id, trigger_source_id,
  title, summary, status, priority, area_name, subject, assignee_label,
  planned_at, started_at, closed_at, created_at, updated_at
) VALUES (
  'run_drone_done_01', 'proj_deling', 'routine', 'drone_patrol', 'tpl_drone_patrol', 'schedule',
  '核心示范田 · 上午巡检',
  '航拍 42 张已回传，巡检归档。',
  'done', 'normal', '示范田一号', '无人机航线 RT-A1', '飞控值班',
  now() - interval '1 day', now() - interval '1 day', now() - interval '22 hours',
  now() - interval '1 day', now() - interval '22 hours'
);
INSERT INTO tc.workflow_run (id, task_id, template_id, status, started_at, finished_at) VALUES
('wr_run_drone_done_01', 'run_drone_done_01', 'tpl_drone_patrol', 'done', now()-interval '1 day', now()-interval '22 hours');
INSERT INTO tc.workflow_step (id, run_id, node_key, title, node_type, sort_ord, status, summary, started_at, finished_at) VALUES
('rn_dd_t', 'wr_run_drone_done_01', 'trigger', '巡检计划触发', 'trigger', 10, 'ok', '计划窗口命中', now()-interval '1 day', now()-interval '1 day'),
('rn_dd_s', 'wr_run_drone_done_01', 'sense', '锁定田块航线', 'sense', 20, 'ok', 'RT-A1 · 4 航带', now()-interval '1 day', now()-interval '23 hours 50 min'),
('rn_dd_k', 'wr_run_drone_done_01', 'task', '下发巡检任务', 'task', 30, 'ok', 'DRONE-JOB-8841', now()-interval '23 hours 50 min', now()-interval '23 hours 45 min'),
('rn_dd_o', 'wr_run_drone_done_01', 'do', '无人机执行', 'do', 40, 'ok', '飞行 11 min', now()-interval '23 hours 40 min', now()-interval '23 hours 25 min'),
('rn_dd_v', 'wr_run_drone_done_01', 'verify', '图像回传校验', 'verify', 50, 'ok', '42/42 完整', now()-interval '23 hours 20 min', now()-interval '22 hours 30 min'),
('rn_dd_c', 'wr_run_drone_done_01', 'close', '巡检归档', 'close', 60, 'ok', '已同步 picture 服务', now()-interval '22 hours 30 min', now()-interval '22 hours');

-- 6) emergency · drone · failed
INSERT INTO tc.task (
  id, project_id, nature_id, kind_id, template_id, trigger_source_id,
  title, summary, status, priority, area_name, subject, assignee_label,
  planned_at, started_at, closed_at, created_at, updated_at
) VALUES (
  'run_drone_fail_02', 'proj_deling', 'emergency', 'drone_patrol', 'tpl_drone_patrol', 'manual',
  '东缘坡地 · 巡检中断',
  '起飞后链路中断，节点 do 失败。',
  'failed', 'high', '东缘坡地', '无人机航线 RT-B3', '飞控值班',
  now() - interval '4 hours', now() - interval '4 hours', now() - interval '3 hours',
  now() - interval '4 hours', now() - interval '3 hours'
);
INSERT INTO tc.workflow_run (id, task_id, template_id, status, started_at, finished_at) VALUES
('wr_run_drone_fail_02', 'run_drone_fail_02', 'tpl_drone_patrol', 'failed', now()-interval '4 hours', now()-interval '3 hours');
INSERT INTO tc.workflow_step (id, run_id, node_key, title, node_type, sort_ord, status, summary, started_at, finished_at) VALUES
('rn_df_t', 'wr_run_drone_fail_02', 'trigger', '巡检计划触发', 'trigger', 10, 'ok', '', now()-interval '4 hours', now()-interval '4 hours'),
('rn_df_s', 'wr_run_drone_fail_02', 'sense', '锁定田块航线', 'sense', 20, 'ok', 'RT-B3', now()-interval '4 hours', now()-interval '3 hours 55 min'),
('rn_df_k', 'wr_run_drone_fail_02', 'task', '下发巡检任务', 'task', 30, 'ok', 'DRONE-JOB-8850', now()-interval '3 hours 55 min', now()-interval '3 hours 50 min'),
('rn_df_o', 'wr_run_drone_fail_02', 'do', '无人机执行', 'do', 40, 'fail', '链路中断 · 已召回', now()-interval '3 hours 45 min', now()-interval '3 hours 20 min'),
('rn_df_v', 'wr_run_drone_fail_02', 'verify', '图像回传校验', 'verify', 50, 'skip', '上游失败跳过', NULL, NULL),
('rn_df_c', 'wr_run_drone_fail_02', 'close', '巡检归档', 'close', 60, 'skip', '标记失败关闭', now()-interval '3 hours', now()-interval '3 hours');
INSERT INTO tc.task_event (task_id, event_type, from_status, to_status, message) VALUES
('run_drone_fail_02', 'status_changed', 'running', 'failed', '飞控链路中断');

-- 7) emergency · agri_work · running (storm)
INSERT INTO tc.task (
  id, project_id, nature_id, kind_id, template_id, trigger_source_id,
  title, summary, status, priority, area_name, subject, assignee_label,
  planned_at, started_at, due_at, created_at, updated_at
) VALUES (
  'run_storm_em_01', 'proj_deling', 'emergency', 'agri_work', 'tpl_agri_irrigate', 'disaster',
  '暴雨过后 · 南坡补灌排涝工单',
  '雨后积水风险 · 应急开单执行中。',
  'running', 'urgent', '南坡低洼带', '灾后田管 / 应急补救', '应急班组',
  now() - interval '90 minutes', now() - interval '90 minutes', now() + interval '3 hours',
  now() - interval '90 minutes', now() - interval '20 minutes'
);
INSERT INTO tc.workflow_run (id, task_id, template_id, status, started_at) VALUES
('wr_run_storm_em_01', 'run_storm_em_01', 'tpl_agri_irrigate', 'running', now()-interval '90 minutes');
INSERT INTO tc.workflow_step (id, run_id, node_key, title, node_type, sort_ord, status, summary, started_at, finished_at) VALUES
('rn_se_t', 'wr_run_storm_em_01', 'trigger', '墒情阈值触发', 'trigger', 10, 'ok', '雨后人工应急触发', now()-interval '90 minutes', now()-interval '90 minutes'),
('rn_se_s', 'wr_run_storm_em_01', 'sense', '土壤/气象摘要', 'sense', 20, 'ok', '低洼积水告警', now()-interval '90 minutes', now()-interval '80 minutes'),
('rn_se_r', 'wr_run_storm_em_01', 'remark', '墒情填空解读', 'remark', 30, 'ok', '建议排涝后浅补灌', now()-interval '80 minutes', now()-interval '75 minutes'),
('rn_se_d', 'wr_run_storm_em_01', 'decide', '是否开灌溉工单', 'decide', 40, 'ok', '应急开单', now()-interval '75 minutes', now()-interval '70 minutes'),
('rn_se_k', 'wr_run_storm_em_01', 'task', '生成农事工单', 'task', 50, 'ok', 'WO-EM-20260715-001', now()-interval '70 minutes', now()-interval '65 minutes'),
('rn_se_o', 'wr_run_storm_em_01', 'do', '田管执行', 'do', 60, 'running', '排涝班组作业中', now()-interval '60 minutes', NULL),
('rn_se_v', 'wr_run_storm_em_01', 'verify', '回写完成凭证', 'verify', 70, 'pending', '', NULL, NULL),
('rn_se_c', 'wr_run_storm_em_01', 'close', '关闭工单', 'close', 80, 'pending', '', NULL, NULL);
INSERT INTO tc.task_event (task_id, event_type, to_status, message) VALUES
('run_storm_em_01', 'created', 'pending', '灾情通道建单'),
('run_storm_em_01', 'run_started', 'running', '应急流程启动');
