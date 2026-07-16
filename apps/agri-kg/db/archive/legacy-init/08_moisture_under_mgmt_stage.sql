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
