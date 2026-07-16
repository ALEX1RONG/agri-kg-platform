-- Purpose: maize use-tree, S0-S5, moisture stages, demo plot (demo seed).
-- Module: apps.agri_kg.db.seed
-- Public: ods.kg_node / crop / stage_link / demo metrics
-- Note: replaces demo KG rows; safe for shared-dev DB, not for third-party data.

-- 07_seed_zhongzi_structure.sql
-- 模块：按桌面「种子/玉米」Obsidian 目录结构入库
-- 结构：玉米 → 籽粒|青贮|鲜食 → S0-S5 → (籽粒)墒情 → VE-R6 → 规则

-- ── 清理旧品种结构 ──
DELETE FROM ads.standard_match_log WHERE crop_id = 'CORN_XIANYU_335';
DELETE FROM ads.decision_event WHERE crop_id = 'CORN_XIANYU_335';
DELETE FROM dws.crop_instance_state WHERE crop_id = 'CORN_XIANYU_335';
DELETE FROM dws.standard_catalog WHERE crop_id = 'CORN_XIANYU_335';
DELETE FROM ods.crop_stage_rules WHERE crop_id = 'CORN_XIANYU_335';
DELETE FROM ods.crop WHERE crop_id = 'CORN_XIANYU_335';
DELETE FROM ods.mgmt_task;
DELETE FROM ods.stage_link;
DELETE FROM ods.kg_node;

-- 旧表规则迁移到新表（若存在）
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_schema = 'dws' AND table_name = 'std_corn_xianyu_335') THEN
        INSERT INTO dws.std_corn_grain_moisture
        SELECT * FROM dws.std_corn_xianyu_335
        ON CONFLICT (rule_id) DO NOTHING;
    END IF;
END $$;

-- ── 目录树 ods.kg_node ──
INSERT INTO ods.kg_node (node_id, parent_id, node_type, node_code, node_name, folder_path, sort_order, meta) VALUES
('CORN', NULL, 'crop', 'CORN', '玉米', '玉米', 0, '{"doc":"00-玉米知识图谱.md"}'::jsonb),

('CORN_GRAIN', 'CORN', 'use', 'GRAIN', '籽粒', '玉米/籽粒', 1, '{"doc":"籽粒/00-籽粒玉米总览.md","density":"耐密4500-5500"}'::jsonb),
('CORN_SILAGE', 'CORN', 'use', 'SILAGE', '青贮', '玉米/青贮', 2, '{"doc":"青贮/00-青贮玉米总览.md","density":"青贮5500-6500"}'::jsonb),
('CORN_FRESH', 'CORN', 'use', 'FRESH', '鲜食', '玉米/鲜食', 3, '{"doc":"鲜食/00-鲜食玉米总览.md","density":"稀植3500-4000"}'::jsonb);

-- 管理阶段 S0-S5（三个用途各一套）
INSERT INTO ods.kg_node (node_id, parent_id, node_type, node_code, node_name, folder_path, sort_order, meta)
SELECT
    'CORN_' || u.use_code || '_' || s.code,
    'CORN_' || u.use_code,
    'mgmt_stage',
    s.code,
    s.name,
    '玉米/' || u.folder || '/' || s.file,
    s.ord,
    jsonb_build_object('monitor_stage', s.monitor)
FROM (VALUES
    ('GRAIN', '籽粒'), ('SILAGE', '青贮'), ('FRESH', '鲜食')
) AS u(use_code, folder)
CROSS JOIN (VALUES
    ('S0', '播种前期', 'S0-播种前期.md', 0, '播前'),
    ('S1', '播种期',   'S1-播种期.md',   1, 'VE初期'),
    ('S2', '苗期',     'S2-苗期.md',     2, 'VE+V6前段'),
    ('S3', '拔节期',   'S3-拔节期.md',   3, 'V6后段'),
    ('S4', '穗期',     'S4-穗期.md',     4, 'VT'),
    ('S5', '花粒期',   'S5-花粒期.md',   5, 'R1→R3→R6')
) AS s(code, name, file, ord, monitor);

-- 监测子阶段 VE-R6：挂在对应 S 管理阶段下（非独立墒情分支）
INSERT INTO ods.kg_node (node_id, parent_id, node_type, node_code, node_name, folder_path, sort_order, meta) VALUES
('MOIST_VE', 'CORN_GRAIN_S2', 'moisture_stage', 'VE', '出苗期', '玉米/籽粒/墒情/VE-出苗期.md', 20, '{"days":"0-10"}'::jsonb),
('MOIST_V6', 'CORN_GRAIN_S3', 'moisture_stage', 'V6', '六叶期', '玉米/籽粒/墒情/V6-六叶期.md', 20, '{"days":"11-35"}'::jsonb),
('MOIST_VT', 'CORN_GRAIN_S4', 'moisture_stage', 'VT', '抽雄期', '玉米/籽粒/墒情/VT-抽雄期.md', 20, '{"days":"36-55","sensitive":true}'::jsonb),
('MOIST_R1', 'CORN_GRAIN_S5', 'moisture_stage', 'R1', '吐丝期', '玉米/籽粒/墒情/R1-吐丝期.md', 20, '{"days":"56-70","sensitive":true}'::jsonb),
('MOIST_R3', 'CORN_GRAIN_S5', 'moisture_stage', 'R3', '乳熟期', '玉米/籽粒/墒情/R3-乳熟期.md', 21, '{"days":"71-105"}'::jsonb),
('MOIST_R6', 'CORN_GRAIN_S5', 'moisture_stage', 'R6', '成熟期', '玉米/籽粒/墒情/R6-成熟期.md', 22, '{"days":"106-125"}'::jsonb);

-- ── 用途 crop 记录（匹配引擎用，不含商业品种名）──
INSERT INTO ods.crop (crop_id, crop_name, variety, use_code, parent_crop_id, variety_traits, growth_stages) VALUES
('CORN', '玉米', NULL, NULL, NULL, '{}'::jsonb, '[]'::jsonb),
('CORN_GRAIN', '玉米', '籽粒', 'GRAIN', 'CORN', '{"purpose":"grain","density":"4500-5500"}'::jsonb, '["S0","S1","S2","S3","S4","S5"]'::jsonb),
('CORN_SILAGE', '玉米', '青贮', 'SILAGE', 'CORN', '{"purpose":"silage","density":"5500-6500"}'::jsonb, '["S0","S1","S2","S3","S4","S5"]'::jsonb),
('CORN_FRESH', '玉米', '鲜食', 'FRESH', 'CORN', '{"purpose":"fresh","density":"3500-4000"}'::jsonb, '["S0","S1","S2","S3","S4","S5"]'::jsonb)
ON CONFLICT (crop_id) DO UPDATE SET
    crop_name = EXCLUDED.crop_name,
    variety = EXCLUDED.variety,
    use_code = EXCLUDED.use_code,
    parent_crop_id = EXCLUDED.parent_crop_id,
    variety_traits = EXCLUDED.variety_traits,
    growth_stages = EXCLUDED.growth_stages;

-- 管理阶段规则（S0-S5，三个用途）
INSERT INTO ods.crop_stage_rules (rule_id, crop_id, stage_code, stage_name, stage_kind, use_code, day_window_start, day_window_end, risk_notes)
SELECT
    'CSR_' || u || '_' || s.code,
    'CORN_' || u,
    s.code,
    s.name,
    'mgmt',
    u,
    s.start_d,
    s.end_d,
    jsonb_build_object('monitor', s.monitor)
FROM (VALUES ('GRAIN'), ('SILAGE'), ('FRESH')) AS t(u)
CROSS JOIN (VALUES
    ('S0', '播种前期', -1, -1, '播前'),
    ('S1', '播种期', 0, 7, 'VE初期'),
    ('S2', '苗期', 8, 35, 'VE+V6前段'),
    ('S3', '拔节期', 36, 55, 'V6后段'),
    ('S4', '穗期', 56, 70, 'VT'),
    ('S5', '花粒期', 71, 125, 'R1→R3→R6')
) AS s(code, name, start_d, end_d, monitor)
ON CONFLICT (rule_id) DO UPDATE SET
    stage_name = EXCLUDED.stage_name,
    stage_kind = EXCLUDED.stage_kind,
    use_code = EXCLUDED.use_code;

-- 墒情阶段规则（仅籽粒，供自动匹配）
INSERT INTO ods.crop_stage_rules (rule_id, crop_id, stage_code, stage_name, stage_kind, use_code, day_window_start, day_window_end, temp_min, temp_max, risk_notes)
VALUES
    ('CSR_GRAIN_VE', 'CORN_GRAIN', 'VE', '出苗期', 'moisture', 'GRAIN', 0, 10, 10, 30, '{"focus":"uniform_emergence"}'::jsonb),
    ('CSR_GRAIN_V6', 'CORN_GRAIN', 'V6', '六叶期', 'moisture', 'GRAIN', 11, 35, 15, 32, '{"focus":"root_development"}'::jsonb),
    ('CSR_GRAIN_VT', 'CORN_GRAIN', 'VT', '抽雄期', 'moisture', 'GRAIN', 36, 55, 18, 35, '{"focus":"water_stress_sensitive"}'::jsonb),
    ('CSR_GRAIN_R1', 'CORN_GRAIN', 'R1', '吐丝期', 'moisture', 'GRAIN', 56, 70, 18, 32, '{"focus":"pollination"}'::jsonb),
    ('CSR_GRAIN_R3', 'CORN_GRAIN', 'R3', '乳熟期', 'moisture', 'GRAIN', 71, 105, 15, 30, '{"focus":"grain_filling"}'::jsonb),
    ('CSR_GRAIN_R6', 'CORN_GRAIN', 'R6', '成熟期', 'moisture', 'GRAIN', 106, 125, 10, 28, '{"focus":"physiological_maturity"}'::jsonb)
ON CONFLICT (rule_id) DO UPDATE SET
    stage_kind = EXCLUDED.stage_kind,
    use_code = EXCLUDED.use_code;

-- 监测子阶段归属（每 VE-R6 唯一对应一个 S 管理阶段）
INSERT INTO ods.stage_link (link_id, use_code, mgmt_stage_code, moisture_stage_code, link_note) VALUES
('OWN_VE_S2', 'GRAIN', 'S2', 'VE', '苗期 · 出苗监测'),
('OWN_V6_S3', 'GRAIN', 'S3', 'V6', '拔节期 · 六叶监测'),
('OWN_VT_S4', 'GRAIN', 'S4', 'VT', '穗期 · 抽雄监测'),
('OWN_R1_S5', 'GRAIN', 'S5', 'R1', '花粒期 · 吐丝监测'),
('OWN_R3_S5', 'GRAIN', 'S5', 'R3', '花粒期 · 乳熟监测'),
('OWN_R6_S5', 'GRAIN', 'S5', 'R6', '花粒期 · 成熟监测');

-- 籽粒管理任务（来自 种子/玉米/籽粒/S0-S5.md）
INSERT INTO ods.mgmt_task (task_id, use_code, stage_code, task_name, sort_order) VALUES
('TASK_GRAIN_S0_01', 'GRAIN', 'S0', '选种', 1),
('TASK_GRAIN_S0_02', 'GRAIN', 'S0', '施肥管理', 2),
('TASK_GRAIN_S0_03', 'GRAIN', 'S0', '灭茬', 3),
('TASK_GRAIN_S0_04', 'GRAIN', 'S0', '耕整地', 4),
('TASK_GRAIN_S1_01', 'GRAIN', 'S1', '精量播种与种肥同播', 1),
('TASK_GRAIN_S1_02', 'GRAIN', 'S1', '滴灌带铺设', 2),
('TASK_GRAIN_S1_03', 'GRAIN', 'S1', '芽前封闭除草', 3),
('TASK_GRAIN_S1_04', 'GRAIN', 'S1', '灌溉及施肥', 4),
('TASK_GRAIN_S2_01', 'GRAIN', 'S2', '放苗（覆膜种植）', 1),
('TASK_GRAIN_S2_02', 'GRAIN', 'S2', '地下害虫防治', 2),
('TASK_GRAIN_S2_03', 'GRAIN', 'S2', '蹲苗', 3),
('TASK_GRAIN_S2_04', 'GRAIN', 'S2', '苗后茎叶除草', 4),
('TASK_GRAIN_S2_05', 'GRAIN', 'S2', '苗期虫害预防', 5),
('TASK_GRAIN_S2_06', 'GRAIN', 'S2', '灌溉防旱防渍', 6),
('TASK_GRAIN_S2_07', 'GRAIN', 'S2', '苗期中耕除草', 7),
('TASK_GRAIN_S3_01', 'GRAIN', 'S3', '化学控旺（防倒）', 1),
('TASK_GRAIN_S3_02', 'GRAIN', 'S3', '灌溉', 2),
('TASK_GRAIN_S3_03', 'GRAIN', 'S3', '追肥', 3),
('TASK_GRAIN_S3_04', 'GRAIN', 'S3', '病虫害防治', 4),
('TASK_GRAIN_S4_01', 'GRAIN', 'S4', '一喷多防（第一次）', 1),
('TASK_GRAIN_S4_02', 'GRAIN', 'S4', '追肥', 2),
('TASK_GRAIN_S4_03', 'GRAIN', 'S4', '追肥（攻穗肥）', 3),
('TASK_GRAIN_S5_01', 'GRAIN', 'S5', '一喷多防（第二次）', 1),
('TASK_GRAIN_S5_02', 'GRAIN', 'S5', '灌溉', 2),
('TASK_GRAIN_S5_03', 'GRAIN', 'S5', '施肥', 3),
('TASK_GRAIN_S5_04', 'GRAIN', 'S5', '适时机械收获', 4);

-- 标准目录（墒情规则表）
INSERT INTO dws.standard_catalog (catalog_id, crop_id, table_name, version, status) VALUES
('CAT_CORN_GRAIN_MOISTURE', 'CORN_GRAIN', 'std_corn_grain_moisture', 3, 'ACTIVE')
ON CONFLICT (catalog_id) DO UPDATE SET
    crop_id = EXCLUDED.crop_id,
    table_name = EXCLUDED.table_name,
    version = EXCLUDED.version;

-- 若规则表为空则从旧表灌入（须用 DO 避免 FROM 不存在的表直接报错）
DO $$
BEGIN
    IF EXISTS (
        SELECT 1 FROM information_schema.tables
        WHERE table_schema = 'dws' AND table_name = 'std_corn_xianyu_335'
    ) AND NOT EXISTS (SELECT 1 FROM dws.std_corn_grain_moisture LIMIT 1) THEN
        INSERT INTO dws.std_corn_grain_moisture (
            rule_id, rule_type, stage_code, rule_name, scope, condition, action,
            priority, confidence_weight
        )
        SELECT rule_id, rule_type, stage_code, rule_name, scope, condition, action,
               priority, confidence_weight
        FROM dws.std_corn_xianyu_335
        ON CONFLICT (rule_id) DO NOTHING;
    END IF;
END $$;

-- 演示地块（须先于 crop_instance_state / plot_latest_metrics）
INSERT INTO ods.plot (plot_id, plot_name, longitude, latitude, soil_texture, irrigation_type, area_mu)
VALUES ('PLOT_DEMO_001', '演示地块-籽粒玉米', 122.26, 43.65, 2, 1, 120.5)
ON CONFLICT (plot_id) DO UPDATE SET
    plot_name = EXCLUDED.plot_name;

-- 演示实例：籽粒用途 + VT 墒情阶段
INSERT INTO dws.crop_instance_state (crop_instance_id, crop_id, plot_id, sow_date, current_stage)
VALUES ('CI_DEMO_2026', 'CORN_GRAIN', 'PLOT_DEMO_001', '2026-04-20', 'VT')
ON CONFLICT (crop_instance_id) DO UPDATE SET
    crop_id = EXCLUDED.crop_id,
    plot_id = EXCLUDED.plot_id,
    current_stage = EXCLUDED.current_stage;

INSERT INTO mock_tsdb.plot_latest_metrics (plot_id, soil_moisture, soil_temp, soil_ec, rain_mm_24h, rain_days_forecast)
VALUES ('PLOT_DEMO_001', 22.5, 26.8, 1.1, 0, 0)
ON CONFLICT (plot_id) DO UPDATE SET
    soil_moisture = EXCLUDED.soil_moisture,
    soil_temp = EXCLUDED.soil_temp,
    observed_at = now();

-- 08_moisture_under_mgmt_stage.sql
-- 模块：墒情子阶段归入 S0-S5，取消独立「墒情」分支
-- 职责：先锁定生长阶段，再在其下读 VE-R6 与匹配规则（演示图谱与运行逻辑一致）

-- 移除独立墒情分支节点（须先 reparent 子节点）
UPDATE ods.kg_node SET parent_id = 'CORN_GRAIN_S2', sort_order = 20 WHERE node_id = 'MOIST_VE';
UPDATE ods.kg_node SET parent_id = 'CORN_GRAIN_S3', sort_order = 20 WHERE node_id = 'MOIST_V6';
UPDATE ods.kg_node SET parent_id = 'CORN_GRAIN_S4', sort_order = 20 WHERE node_id = 'MOIST_VT';
UPDATE ods.kg_node SET parent_id = 'CORN_GRAIN_S5', sort_order = 20 WHERE node_id = 'MOIST_R1';
UPDATE ods.kg_node SET parent_id = 'CORN_GRAIN_S5', sort_order = 21 WHERE node_id = 'MOIST_R3';
UPDATE ods.kg_node SET parent_id = 'CORN_GRAIN_S5', sort_order = 22 WHERE node_id = 'MOIST_R6';

DELETE FROM ods.kg_node WHERE node_id = 'CORN_GRAIN_MOISTURE';

-- 阶段归属：监测子阶段 → 主管理阶段（匹配引擎 / 图谱共用）
DELETE FROM ods.stage_link;

INSERT INTO ods.stage_link (link_id, use_code, mgmt_stage_code, moisture_stage_code, link_note) VALUES
('OWN_VE_S2', 'GRAIN', 'S2', 'VE', '苗期 · 出苗监测'),
('OWN_V6_S3', 'GRAIN', 'S3', 'V6', '拔节期 · 六叶监测'),
('OWN_VT_S4', 'GRAIN', 'S4', 'VT', '穗期 · 抽雄监测'),
('OWN_R1_S5', 'GRAIN', 'S5', 'R1', '花粒期 · 吐丝监测'),
('OWN_R3_S5', 'GRAIN', 'S5', 'R3', '花粒期 · 乳熟监测'),
('OWN_R6_S5', 'GRAIN', 'S5', 'R6', '花粒期 · 成熟监测');
