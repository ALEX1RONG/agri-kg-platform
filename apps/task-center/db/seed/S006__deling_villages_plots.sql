-- Purpose: seed 德龄山 1–4 村 + 地块，并把现有任务挂到村/地块。
-- Module: apps.task-center.db
-- Public: S006__deling_villages_plots

INSERT INTO tc.village (id, project_id, code, title, summary, sort_ord) VALUES
  ('vil_deling_1', 'proj_deling', 'v1', '1村', '德龄山项目演示村组（占位名）。', 10),
  ('vil_deling_2', 'proj_deling', 'v2', '2村', '德龄山项目演示村组（占位名）。', 20),
  ('vil_deling_3', 'proj_deling', 'v3', '3村', '德龄山项目演示村组（占位名）。', 30),
  ('vil_deling_4', 'proj_deling', 'v4', '4村', '德龄山项目演示村组（占位名）。', 40)
ON CONFLICT (id) DO UPDATE SET
  title = EXCLUDED.title,
  summary = EXCLUDED.summary,
  sort_ord = EXCLUDED.sort_ord;

INSERT INTO tc.plot (id, village_id, code, title, sort_ord) VALUES
  ('plot_v1_a01', 'vil_deling_1', 'A01', 'A01地块', 10),
  ('plot_v1_a03', 'vil_deling_1', 'A03', 'A03地块', 20),
  ('plot_v2_b02', 'vil_deling_2', 'B02', 'B02地块', 10),
  ('plot_v2_b07', 'vil_deling_2', 'B07', 'B07地块', 20),
  ('plot_v3_c12', 'vil_deling_3', 'C12', 'C12地块', 10),
  ('plot_v3_c15', 'vil_deling_3', 'C15', 'C15地块', 20),
  ('plot_v4_d03', 'vil_deling_4', 'D03', 'D03地块', 10),
  ('plot_v4_d09', 'vil_deling_4', 'D09', 'D09地块', 20)
ON CONFLICT (id) DO UPDATE SET
  title = EXCLUDED.title,
  sort_ord = EXCLUDED.sort_ord;

-- Map existing demo tasks → village + plot (and normalize area_name to 地块)
UPDATE tc.task t SET
  village_id = v.village_id,
  plot_id = v.plot_id,
  area_name = v.area_name
FROM (VALUES
  ('run_pest_done_01', 'vil_deling_1', 'plot_v1_a01', 'A01地块'),
  ('run_pest_run_02',  'vil_deling_2', 'plot_v2_b07', 'B07地块'),
  ('run_irr_run_01',   'vil_deling_3', 'plot_v3_c12', 'C12地块'),
  ('run_irr_pend_02',  'vil_deling_1', 'plot_v1_a03', 'A03地块'),
  ('run_drone_done_01','vil_deling_4', 'plot_v4_d03', 'D03地块'),
  ('run_drone_fail_02','vil_deling_4', 'plot_v4_d09', 'D09地块'),
  ('run_storm_em_01',  'vil_deling_3', 'plot_v3_c15', 'C15地块'),
  ('run_irr_no_03',    'vil_deling_2', 'plot_v2_b02', 'B02地块')
) AS v(task_id, village_id, plot_id, area_name)
WHERE t.id = v.task_id;
