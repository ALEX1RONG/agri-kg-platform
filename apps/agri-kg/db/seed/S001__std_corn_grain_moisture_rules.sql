-- Purpose: grain-corn moisture standard rules (idempotent upsert).
-- Module: apps.agri_kg.db.seed
-- Public: dws.std_corn_grain_moisture rows

-- 05_seed_corn_rules.sql
-- 模块：先玉335 标准规则库（全生育期）
-- 职责：每阶段 NORM / ADVICE / ALERT，供匹配引擎与 Dashboard 可视化

INSERT INTO dws.std_corn_grain_moisture (
    rule_id, rule_type, stage_code, rule_name, scope, condition, action,
    priority, confidence_weight, source, is_active
)
VALUES

-- ========== VE 出苗期（0-10 天）==========
(
    'STD_CORN_VE_NORM_MOIST', 'NORM', 'VE', 'VE期土壤湿度标准',
    '{}'::jsonb,
    '{"soil_moisture": {"min": 24, "max": 40}}'::jsonb,
    '{"status": "NORMAL", "human_hint": "出苗期土壤湿度适宜，利于整齐出苗"}'::jsonb,
    10, 0.85, 'RULE', true
),
(
    'STD_CORN_VE_ADVICE_IRRIG', 'ADVICE', 'VE', 'VE期补墒促苗',
    '{"irrigation_type": [1, 2]}'::jsonb,
    '{"soil_moisture": {"min": 20, "max": 24}, "rain_days_forecast": {"max": 1}}'::jsonb,
    '{"action_code": "IRRIGATE_LIGHT", "human_hint": "土壤偏干且近期少雨，建议小水漫灌或滴灌补墒，促进出苗整齐；避免大水冲刷露种"}'::jsonb,
    30, 0.82, 'RULE', true
),
(
    'STD_CORN_VE_ADVICE_COLD', 'ADVICE', 'VE', 'VE期低温缓苗',
    '{}'::jsonb,
    '{"soil_temp": {"lt": 12}, "soil_moisture": {"min": 22, "max": 38}}'::jsonb,
    '{"action_code": "MONITOR_EMERGENCE", "human_hint": "地温偏低，出苗可能缓慢；避免过早灌溉降低地温，待气温回升后观察缺苗情况再决定是否补种"}'::jsonb,
    25, 0.75, 'RULE', true
),
(
    'STD_CORN_VE_ALERT_DROUGHT', 'ALERT', 'VE', 'VE期干旱缺苗警报',
    '{}'::jsonb,
    '{"soil_moisture": {"lt": 18}}'::jsonb,
    '{"action_code": "IRRIGATE_URGENT", "severity": "HIGH", "human_hint": "土壤严重偏干，出苗受阻风险高；立即补墒并检查播种深度与镇压质量，必要时局部补种"}'::jsonb,
    100, 0.95, 'RULE', true
),
(
    'STD_CORN_VE_ALERT_WATERLOG', 'ALERT', 'VE', 'VE期渍涝烂种警报',
    '{}'::jsonb,
    '{"soil_moisture": {"gt": 46}, "rain_days_forecast": {"gte": 2}}'::jsonb,
    '{"action_code": "DRAIN_CHECK", "severity": "HIGH", "human_hint": "土壤过湿且持续阴雨，易烂种缺苗；开沟排水、暂停灌溉，雨后及时查苗补种"}'::jsonb,
    95, 0.92, 'RULE', true
),

-- ========== V6 六叶期（11-35 天）==========
(
    'STD_CORN_V6_NORM_MOIST', 'NORM', 'V6', 'V6期土壤湿度标准',
    '{}'::jsonb,
    '{"soil_moisture": {"min": 26, "max": 42}}'::jsonb,
    '{"status": "NORMAL", "human_hint": "六叶期根系扩展良好，土壤墒情处于适宜区间"}'::jsonb,
    10, 0.85, 'RULE', true
),
(
    'STD_CORN_V6_ADVICE_IRRIG', 'ADVICE', 'V6', 'V6期拔节前水肥',
    '{"irrigation_type": [1, 2]}'::jsonb,
    '{"soil_moisture": {"min": 26, "max": 32}, "rain_days_forecast": {"max": 2}}'::jsonb,
    '{"action_code": "IRRIGATE_MODERATE", "human_hint": "墒情略偏低，建议结合小喇叭口期前追施尿素，滴灌或沟灌补水，促进拔节与根系下扎"}'::jsonb,
    35, 0.8, 'RULE', true
),
(
    'STD_CORN_V6_ADVICE_WEED', 'ADVICE', 'V6', 'V6期化学除草窗口',
    '{}'::jsonb,
    '{"soil_moisture": {"min": 28, "max": 40}, "soil_temp": {"min": 15, "max": 30}}'::jsonb,
    '{"action_code": "HERBICIDE_WINDOW", "human_hint": "墒情与地温适宜，处于苗后除草适期；请按当地登记药剂与玉米叶龄施药，避免高温大风天喷雾"}'::jsonb,
    20, 0.78, 'RULE', true
),
(
    'STD_CORN_V6_ALERT_DROUGHT', 'ALERT', 'V6', 'V6期干旱抑根警报',
    '{}'::jsonb,
    '{"soil_moisture": {"lt": 22}}'::jsonb,
    '{"action_code": "IRRIGATE_URGENT", "severity": "HIGH", "human_hint": "六叶期严重缺水将抑制根系与后续拔节；尽快灌溉，并检查滴灌带堵塞与压力"}'::jsonb,
    100, 0.94, 'RULE', true
),
(
    'STD_CORN_V6_ALERT_WATERLOG', 'ALERT', 'V6', 'V6期渍涝警报',
    '{}'::jsonb,
    '{"soil_moisture": {"gt": 50}, "rain_mm_24h": {"gte": 25}}'::jsonb,
    '{"action_code": "DRAIN_CHECK", "severity": "MEDIUM", "human_hint": "土壤过湿且近期雨量大，根系缺氧风险上升；清沟排水、中耕散墒，暂停灌溉"}'::jsonb,
    90, 0.88, 'RULE', true
),

-- ========== VT 抽雄期（36-55 天）==========
(
    'STD_CORN_VT_NORM_MOIST', 'NORM', 'VT', 'VT期土壤湿度标准',
    '{}'::jsonb,
    '{"soil_moisture": {"min": 28, "max": 42}}'::jsonb,
    '{"status": "NORMAL", "human_hint": "抽雄期土壤湿度处于适宜区间，利于雄穗抽出与花粉形成"}'::jsonb,
    10, 0.85, 'RULE', true
),
(
    'STD_CORN_VT_ADVICE_IRRIG', 'ADVICE', 'VT', 'VT期常规灌溉建议',
    '{"irrigation_type": [1, 2]}'::jsonb,
    '{"soil_moisture": {"min": 30, "max": 38}, "rain_days_forecast": {"max": 1}}'::jsonb,
    '{"action_code": "IRRIGATE_LIGHT", "human_hint": "建议小水勤灌，保持30-38%体积含水率，避免抽雄期水分胁迫影响花粉活力"}'::jsonb,
    20, 0.8, 'RULE', true
),
(
    'STD_CORN_VT_ADVICE_HEAT', 'ADVICE', 'VT', 'VT期高温热害提示',
    '{}'::jsonb,
    '{"soil_temp": {"gt": 30}, "soil_moisture": {"min": 28, "max": 42}}'::jsonb,
    '{"action_code": "HEAT_STRESS_MITIGATE", "human_hint": "地温偏高，结合早晚小水灌溉或叶面补水降温，避免中午高温时段大水灌溉"}'::jsonb,
    40, 0.76, 'RULE', true
),
(
    'STD_CORN_VT_ALERT_DROUGHT', 'ALERT', 'VT', 'VT期干旱警报',
    '{}'::jsonb,
    '{"soil_moisture": {"lt": 25}}'::jsonb,
    '{"action_code": "IRRIGATE_URGENT", "severity": "HIGH", "human_hint": "土壤湿度低于25%，抽雄期严重缺水风险，请立即灌溉并检查滴灌系统；此期缺水对产量影响最大"}'::jsonb,
    100, 0.95, 'RULE', true
),
(
    'STD_CORN_VT_ALERT_WATERLOG', 'ALERT', 'VT', 'VT期渍涝警报',
    '{}'::jsonb,
    '{"soil_moisture": {"gt": 48}, "rain_days_forecast": {"gte": 3}}'::jsonb,
    '{"action_code": "DRAIN_CHECK", "severity": "MEDIUM", "human_hint": "土壤过湿且连续阴雨，检查排水沟并暂停灌溉，防止根系缺氧影响雄穗发育"}'::jsonb,
    90, 0.9, 'RULE', true
),
(
    'STD_CORN_VT_ALERT_HEAT', 'ALERT', 'VT', 'VT期极端高温警报',
    '{}'::jsonb,
    '{"soil_temp": {"gt": 35}}'::jsonb,
    '{"action_code": "HEAT_ALERT", "severity": "MEDIUM", "human_hint": "地温超过35℃，花粉失活风险显著增加；优先保证墒情，可考虑早晚灌溉，并关注后续吐丝授粉情况"}'::jsonb,
    85, 0.88, 'RULE', true
),

-- ========== R1 吐丝期（56-70 天）==========
(
    'STD_CORN_R1_NORM_MOIST', 'NORM', 'R1', 'R1期土壤湿度标准',
    '{}'::jsonb,
    '{"soil_moisture": {"min": 30, "max": 44}}'::jsonb,
    '{"status": "NORMAL", "human_hint": "吐丝期墒情适宜，利于花丝伸长与授粉结实"}'::jsonb,
    10, 0.86, 'RULE', true
),
(
    'STD_CORN_R1_ADVICE_IRRIG', 'ADVICE', 'R1', 'R1期保花保粒灌溉',
    '{"irrigation_type": [1, 2]}'::jsonb,
    '{"soil_moisture": {"min": 28, "max": 34}, "rain_days_forecast": {"max": 1}}'::jsonb,
    '{"action_code": "IRRIGATE_LIGHT", "human_hint": "吐丝授粉关键期墒情略低，建议小水勤灌保持花丝湿润，避免“卡脖旱”导致缺粒"}'::jsonb,
    45, 0.85, 'RULE', true
),
(
    'STD_CORN_R1_ADVICE_POLLINATION', 'ADVICE', 'R1', 'R1期授粉管理',
    '{}'::jsonb,
    '{"soil_moisture": {"min": 30, "max": 42}, "rain_days_forecast": {"gte": 2}}'::jsonb,
    '{"action_code": "POLLINATION_CARE", "human_hint": "连续阴雨可能影响授粉；雨后及时排水，必要时人工辅助授粉或关注散粉与吐丝期是否同步"}'::jsonb,
    30, 0.8, 'RULE', true
),
(
    'STD_CORN_R1_ALERT_DROUGHT', 'ALERT', 'R1', 'R1期干旱缺粒警报',
    '{}'::jsonb,
    '{"soil_moisture": {"lt": 26}}'::jsonb,
    '{"action_code": "IRRIGATE_URGENT", "severity": "HIGH", "human_hint": "吐丝期严重缺水，花丝易干枯导致授粉不良；立即灌溉，优先保证穗位附近墒情"}'::jsonb,
    100, 0.96, 'RULE', true
),
(
    'STD_CORN_R1_ALERT_WATERLOG', 'ALERT', 'R1', 'R1期渍涝授粉不良警报',
    '{}'::jsonb,
    '{"soil_moisture": {"gt": 48}, "rain_days_forecast": {"gte": 3}}'::jsonb,
    '{"action_code": "DRAIN_CHECK", "severity": "HIGH", "human_hint": "过湿渍涝叠加连阴雨，授粉不良与空粒风险高；紧急排水并暂停灌溉，评估是否需要补授粉"}'::jsonb,
    95, 0.91, 'RULE', true
),

-- ========== R3 乳熟期（71-105 天）==========
(
    'STD_CORN_R3_NORM_MOIST', 'NORM', 'R3', 'R3期土壤湿度标准',
    '{}'::jsonb,
    '{"soil_moisture": {"min": 28, "max": 40}}'::jsonb,
    '{"status": "NORMAL", "human_hint": "乳熟期墒情稳定，利于籽粒灌浆增重"}'::jsonb,
    10, 0.85, 'RULE', true
),
(
    'STD_CORN_R3_ADVICE_IRRIG', 'ADVICE', 'R3', 'R3期灌浆补水',
    '{"irrigation_type": [1, 2]}'::jsonb,
    '{"soil_moisture": {"min": 26, "max": 32}, "rain_days_forecast": {"max": 2}}'::jsonb,
    '{"action_code": "IRRIGATE_MODERATE", "human_hint": "灌浆期墒情偏低，适量补水维持叶片功能，防止 premature 脱水导致粒重下降"}'::jsonb,
    35, 0.82, 'RULE', true
),
(
    'STD_CORN_R3_ADVICE_REDUCE_N', 'ADVICE', 'R3', 'R3期控水防贪青',
    '{}'::jsonb,
    '{"soil_moisture": {"gt": 42}, "rain_days_forecast": {"gte": 2}}'::jsonb,
    '{"action_code": "REDUCE_IRRIGATION", "human_hint": "墒情偏高且多阴雨，应停止灌溉并加强排水，防止贪青晚熟与青枯病风险"}'::jsonb,
    25, 0.78, 'RULE', true
),
(
    'STD_CORN_R3_ALERT_DROUGHT', 'ALERT', 'R3', 'R3期干旱粒重下降警报',
    '{}'::jsonb,
    '{"soil_moisture": {"lt": 24}}'::jsonb,
    '{"action_code": "IRRIGATE_URGENT", "severity": "HIGH", "human_hint": "乳熟期严重缺水将导致灌浆不足、粒重显著下降；尽快灌溉，优先保证中部叶片功能"}'::jsonb,
    100, 0.93, 'RULE', true
),
(
    'STD_CORN_R3_ALERT_WATERLOG', 'ALERT', 'R3', 'R3期渍涝青枯警报',
    '{}'::jsonb,
    '{"soil_moisture": {"gt": 46}, "rain_mm_24h": {"gte": 30}}'::jsonb,
    '{"action_code": "DRAIN_CHECK", "severity": "MEDIUM", "human_hint": "过湿易诱发青枯与倒伏；立即排水，避免大水漫灌，并巡查茎基腐病"}'::jsonb,
    90, 0.89, 'RULE', true
),

-- ========== R6 成熟期（106-125 天）==========
(
    'STD_CORN_R6_NORM_MOIST', 'NORM', 'R6', 'R6期土壤湿度标准',
    '{}'::jsonb,
    '{"soil_moisture": {"min": 20, "max": 36}}'::jsonb,
    '{"status": "NORMAL", "human_hint": "成熟期墒情适中，利于生理成熟与机械收获"}'::jsonb,
    10, 0.84, 'RULE', true
),
(
    'STD_CORN_R6_ADVICE_HARVEST', 'ADVICE', 'R6', 'R6期适期收获建议',
    '{}'::jsonb,
    '{"soil_moisture": {"min": 18, "max": 30}, "soil_temp": {"min": 12, "max": 28}}'::jsonb,
    '{"action_code": "HARVEST_READY", "human_hint": "墒情与地温适宜收获；关注籽粒黑层与含水率，建议粒含水率约25-30%时启动机械收获"}'::jsonb,
    30, 0.8, 'RULE', true
),
(
    'STD_CORN_R6_ADVICE_STOP_IRRIG', 'ADVICE', 'R6', 'R6期停灌促熟',
    '{"irrigation_type": [1, 2]}'::jsonb,
    '{"soil_moisture": {"gt": 32}}'::jsonb,
    '{"action_code": "STOP_IRRIGATION", "human_hint": "接近收获，墒情偏高；停止灌溉促进脱水降含水率，便于晾晒与储存"}'::jsonb,
    25, 0.77, 'RULE', true
),
(
    'STD_CORN_R6_ALERT_WATERLOG', 'ALERT', 'R6', 'R6期过湿延迟收获警报',
    '{}'::jsonb,
    '{"soil_moisture": {"gt": 42}, "rain_days_forecast": {"gte": 3}}'::jsonb,
    '{"action_code": "DRAIN_CHECK", "severity": "MEDIUM", "human_hint": "成熟期过湿且连阴雨，机收困难、霉变风险上升；清沟排水，抢晴收获或调整烘干计划"}'::jsonb,
    85, 0.87, 'RULE', true
),
(
    'STD_CORN_R6_ALERT_LODGING', 'ALERT', 'R6', 'R6期倒伏风险警报',
    '{}'::jsonb,
    '{"rain_mm_24h": {"gte": 40}, "soil_moisture": {"gt": 38}}'::jsonb,
    '{"action_code": "LODGING_CHECK", "severity": "MEDIUM", "human_hint": "暴雨叠加高墒，倒伏风险增加；雨后及时巡查倒伏地块，调整机收方向并优先抢收"}'::jsonb,
    80, 0.85, 'RULE', true
)

ON CONFLICT (rule_id) DO UPDATE SET
    rule_type = EXCLUDED.rule_type,
    stage_code = EXCLUDED.stage_code,
    rule_name = EXCLUDED.rule_name,
    scope = EXCLUDED.scope,
    condition = EXCLUDED.condition,
    action = EXCLUDED.action,
    priority = EXCLUDED.priority,
    confidence_weight = EXCLUDED.confidence_weight,
    source = EXCLUDED.source,
    is_active = EXCLUDED.is_active;
