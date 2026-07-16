-- Purpose: provisional tc↔ods plot links for 德龄山 (easy to rewrite later).
-- Module: apps.agri_kg.db.seed
-- Public: S005__deling_plot_link
--
-- Soft coupling rules:
-- - No FK to tc.* (tc may apply after agri-schema).
-- - A01 → PLOT_DEMO_001 (has crop + mock metrics today).
-- - Other plots share PLOT_DEMO_001 as provisional until real ods rows land.
-- - Replace ods_plot_id / status / note anytime; keep tc_plot_id stable if possible.

INSERT INTO agri_meta.plot_link (
  id, tc_plot_id, ods_plot_id, project_code, village_code, plot_code, status, note
) VALUES
(
  'plink_v1_a01', 'plot_v1_a01', 'PLOT_DEMO_001',
  'deling-shan', 'v1', 'A01', 'active',
  'Primary demo link: agri matcher + mock_tsdb metrics live on PLOT_DEMO_001.'
),
(
  'plink_v1_a03', 'plot_v1_a03', 'PLOT_DEMO_001',
  'deling-shan', 'v1', 'A03', 'provisional',
  'Shares PLOT_DEMO_001 until a dedicated ods.plot exists.'
),
(
  'plink_v2_b02', 'plot_v2_b02', 'PLOT_DEMO_001',
  'deling-shan', 'v2', 'B02', 'provisional',
  'Shares PLOT_DEMO_001 until a dedicated ods.plot exists.'
),
(
  'plink_v2_b07', 'plot_v2_b07', 'PLOT_DEMO_001',
  'deling-shan', 'v2', 'B07', 'provisional',
  'Shares PLOT_DEMO_001 until a dedicated ods.plot exists.'
),
(
  'plink_v3_c12', 'plot_v3_c12', 'PLOT_DEMO_001',
  'deling-shan', 'v3', 'C12', 'provisional',
  'Shares PLOT_DEMO_001 until a dedicated ods.plot exists.'
),
(
  'plink_v3_c15', 'plot_v3_c15', 'PLOT_DEMO_001',
  'deling-shan', 'v3', 'C15', 'provisional',
  'Shares PLOT_DEMO_001 until a dedicated ods.plot exists.'
),
(
  'plink_v4_d03', 'plot_v4_d03', 'PLOT_DEMO_001',
  'deling-shan', 'v4', 'D03', 'provisional',
  'Shares PLOT_DEMO_001 until a dedicated ods.plot exists.'
),
(
  'plink_v4_d09', 'plot_v4_d09', 'PLOT_DEMO_001',
  'deling-shan', 'v4', 'D09', 'provisional',
  'Shares PLOT_DEMO_001 until a dedicated ods.plot exists.'
)
ON CONFLICT (tc_plot_id) DO UPDATE SET
  ods_plot_id = EXCLUDED.ods_plot_id,
  project_code = EXCLUDED.project_code,
  village_code = EXCLUDED.village_code,
  plot_code = EXCLUDED.plot_code,
  status = EXCLUDED.status,
  note = EXCLUDED.note,
  updated_at = now();
