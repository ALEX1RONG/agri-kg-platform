-- 04_seed_corn.sql
-- 模块：先玉335 玉米样板数据
-- 职责：地块、品种、生育期、标准目录注册、模拟读数（规则见 05_seed_corn_rules.sql）

INSERT INTO ods.plot (plot_id, plot_name, longitude, latitude, soil_texture, irrigation_type, area_mu)
VALUES ('PLOT_DEMO_001', '演示地块-先玉335', 122.26, 43.65, 2, 1, 120.5)
ON CONFLICT (plot_id) DO NOTHING;

INSERT INTO ods.crop (crop_id, crop_name, variety, variety_traits, growth_stages)
VALUES (
    'CORN_XIANYU_335',
    '玉米',
    '先玉335',
    '{
        "drought_tolerance": "medium",
        "maturity_days": 125,
        "region": "东北 / 黄淮海",
        "plant_type": "semi_compact",
        "ear_type": "large_ear",
        "recommended_density_per_mu": 4500,
        "sensitive_stages": ["VT", "R1"],
        "water_critical_stages": ["VT", "R1", "R3"],
        "notes": "抽雄吐丝期对水分最敏感，乳熟期需稳水保粒重"
    }'::jsonb,
    '["VE", "V6", "VT", "R1", "R3", "R6"]'::jsonb
)
ON CONFLICT (crop_id) DO UPDATE SET
    variety_traits = EXCLUDED.variety_traits,
    growth_stages = EXCLUDED.growth_stages;

-- 6 个生育期：播种后天数窗口 + 适宜地温参考（temp_min/max 供后续扩展）
INSERT INTO ods.crop_stage_rules (
    rule_id, crop_id, stage_code, stage_name,
    temp_min, temp_max, day_window_start, day_window_end, risk_notes
)
VALUES
    (
        'CSR_CORN_VE', 'CORN_XIANYU_335', 'VE', '出苗期',
        10, 30, 0, 10,
        '{"focus": "uniform_emergence", "risk": "低温烂种、渍涝缺苗"}'::jsonb
    ),
    (
        'CSR_CORN_V6', 'CORN_XIANYU_335', 'V6', '六叶期',
        15, 32, 11, 35,
        '{"focus": "root_development", "risk": "蹲苗过度影响拔节"}'::jsonb
    ),
    (
        'CSR_CORN_VT', 'CORN_XIANYU_335', 'VT', '抽雄期',
        18, 35, 36, 55,
        '{"focus": "water_stress_sensitive", "risk": "雄穗分化受阻、花粉活力下降"}'::jsonb
    ),
    (
        'CSR_CORN_R1', 'CORN_XIANYU_335', 'R1', '吐丝期',
        18, 32, 56, 70,
        '{"focus": "pollination", "risk": "花丝干枯、授粉不良导致缺粒"}'::jsonb
    ),
    (
        'CSR_CORN_R3', 'CORN_XIANYU_335', 'R3', '乳熟期',
        15, 30, 71, 105,
        '{"focus": "grain_filling", "risk": "脱水过快粒重下降、渍涝青枯"}'::jsonb
    ),
    (
        'CSR_CORN_R6', 'CORN_XIANYU_335', 'R6', '成熟期',
        10, 28, 106, 125,
        '{"focus": "physiological_maturity", "risk": "过湿延迟收获、倒伏"}'::jsonb
    )
ON CONFLICT (rule_id) DO UPDATE SET
    stage_name = EXCLUDED.stage_name,
    temp_min = EXCLUDED.temp_min,
    temp_max = EXCLUDED.temp_max,
    day_window_start = EXCLUDED.day_window_start,
    day_window_end = EXCLUDED.day_window_end,
    risk_notes = EXCLUDED.risk_notes;

INSERT INTO dws.standard_catalog (catalog_id, crop_id, table_name, version, status)
VALUES ('CAT_CORN_XIANYU_335', 'CORN_XIANYU_335', 'std_corn_xianyu_335', 2, 'ACTIVE')
ON CONFLICT (catalog_id) DO UPDATE SET version = EXCLUDED.version;

INSERT INTO dws.crop_instance_state (crop_instance_id, crop_id, plot_id, sow_date, current_stage)
VALUES ('CI_DEMO_2026', 'CORN_XIANYU_335', 'PLOT_DEMO_001', '2026-04-20', 'VT')
ON CONFLICT (crop_instance_id) DO NOTHING;

-- 模拟 TSDB：VT 期干旱场景（应命中 VT 干旱 ALERT）
INSERT INTO mock_tsdb.plot_latest_metrics (plot_id, soil_moisture, soil_temp, soil_ec, rain_mm_24h, rain_days_forecast)
VALUES ('PLOT_DEMO_001', 22.5, 26.8, 1.1, 0, 0)
ON CONFLICT (plot_id) DO UPDATE SET
    soil_moisture = EXCLUDED.soil_moisture,
    soil_temp = EXCLUDED.soil_temp,
    observed_at = now();
