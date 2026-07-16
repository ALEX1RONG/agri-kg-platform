-- Purpose: fill a few demo step outputs so node detail pane has sample evidence.
-- Module: apps.task-center.db
-- Public: S004__step_output_samples

UPDATE tc.workflow_step
SET output = '{"images":3,"note":"有效虫情图 3 张"}'::jsonb
WHERE id = 'rn_pd_s';

UPDATE tc.workflow_step
SET output = '{"verdict":"mirror_check","confidence":0.62}'::jsonb
WHERE id = 'rn_pd_r';

UPDATE tc.workflow_step
SET output = '{"work_order":"WO-20260715-031","action":"浅灌"}'::jsonb
WHERE id = 'rn_ir_k';

UPDATE tc.workflow_step
SET output = '{"frames":42,"route":"RT-A1"}'::jsonb
WHERE id = 'rn_dd_v';

UPDATE tc.workflow_step
SET output = '{"error":"link_lost","action":"recall"}'::jsonb
WHERE id = 'rn_df_o';
