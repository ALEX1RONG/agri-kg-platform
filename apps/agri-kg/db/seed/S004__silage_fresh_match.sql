-- Purpose: register silage/fresh in catalog; copy moisture stages + stage_link from grain.
-- Module: apps.agri_kg.db.seed
-- Public: CORN_SILAGE / CORN_FRESH matchable; stage_link for task lookup
-- Note: 暂复用籽粒墒情标准表；青贮/鲜食专用 NORM 后续再拆。

-- 标准目录：三种用途均可匹配（共用籽粒墒情规则库）
INSERT INTO dws.standard_catalog (catalog_id, crop_id, table_name, version, status) VALUES
('CAT_CORN_SILAGE_MOISTURE', 'CORN_SILAGE', 'std_corn_grain_moisture', 1, 'ACTIVE'),
('CAT_CORN_FRESH_MOISTURE', 'CORN_FRESH', 'std_corn_grain_moisture', 1, 'ACTIVE')
ON CONFLICT (catalog_id) DO UPDATE SET
    crop_id = EXCLUDED.crop_id,
    table_name = EXCLUDED.table_name,
    status = EXCLUDED.status;

-- 墒情阶段规则：从籽粒复制到青贮/鲜食（匹配 UI 阶段列表 + 日窗）
INSERT INTO ods.crop_stage_rules (
    rule_id, crop_id, stage_code, stage_name, stage_kind, use_code,
    day_window_start, day_window_end, temp_min, temp_max, risk_notes
)
SELECT
    replace(rule_id, '_GRAIN_', '_' || u.use_code || '_'),
    'CORN_' || u.use_code,
    stage_code,
    stage_name,
    stage_kind,
    u.use_code,
    day_window_start,
    day_window_end,
    temp_min,
    temp_max,
    risk_notes
FROM ods.crop_stage_rules g
CROSS JOIN (VALUES ('SILAGE'), ('FRESH')) AS u(use_code)
WHERE g.crop_id = 'CORN_GRAIN'
  AND g.stage_kind = 'moisture'
ON CONFLICT (rule_id) DO UPDATE SET
    stage_name = EXCLUDED.stage_name,
    day_window_start = EXCLUDED.day_window_start,
    day_window_end = EXCLUDED.day_window_end,
    temp_min = EXCLUDED.temp_min,
    temp_max = EXCLUDED.temp_max;

-- 墒情 → 管理阶段归属（供农事任务解析）
INSERT INTO ods.stage_link (link_id, use_code, mgmt_stage_code, moisture_stage_code, link_note)
SELECT
    replace(link_id, 'OWN_', 'OWN_' || lower(u.use_code) || '_'),
    u.use_code,
    mgmt_stage_code,
    moisture_stage_code,
    link_note
FROM ods.stage_link g
CROSS JOIN (VALUES ('SILAGE'), ('FRESH')) AS u(use_code)
WHERE g.use_code = 'GRAIN'
ON CONFLICT (link_id) DO UPDATE SET
    mgmt_stage_code = EXCLUDED.mgmt_stage_code,
    moisture_stage_code = EXCLUDED.moisture_stage_code,
    link_note = EXCLUDED.link_note;
