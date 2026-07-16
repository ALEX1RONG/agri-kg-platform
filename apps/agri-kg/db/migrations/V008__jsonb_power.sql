-- Purpose: lean on Postgres JSONB — GIN indexes, generated columns, match functions, query views.
-- Module: apps.agri_kg.db.migrations
-- Public: dws.metric_satisfies, dws.scope_satisfies, dws.v_moisture_norm, GIN indexes

-- ── Generated columns: hoist common JSON paths for btree filter/sort ──
ALTER TABLE dws.std_corn_grain_moisture
    ADD COLUMN IF NOT EXISTS cond_soil_moisture_min REAL
        GENERATED ALWAYS AS ((condition -> 'soil_moisture' ->> 'min')::real) STORED;

ALTER TABLE dws.std_corn_grain_moisture
    ADD COLUMN IF NOT EXISTS cond_soil_moisture_max REAL
        GENERATED ALWAYS AS ((condition -> 'soil_moisture' ->> 'max')::real) STORED;

ALTER TABLE dws.std_corn_grain_moisture
    ADD COLUMN IF NOT EXISTS cond_soil_moisture_lt REAL
        GENERATED ALWAYS AS ((condition -> 'soil_moisture' ->> 'lt')::real) STORED;

ALTER TABLE dws.std_corn_grain_moisture
    ADD COLUMN IF NOT EXISTS action_code TEXT
        GENERATED ALWAYS AS (action ->> 'action_code') STORED;

ALTER TABLE dws.std_corn_grain_moisture
    ADD COLUMN IF NOT EXISTS human_hint TEXT
        GENERATED ALWAYS AS (action ->> 'human_hint') STORED;

CREATE INDEX IF NOT EXISTS idx_std_moist_norm_bounds
    ON dws.std_corn_grain_moisture (stage_code, cond_soil_moisture_min, cond_soil_moisture_max)
    WHERE rule_type = 'NORM' AND is_active;

CREATE INDEX IF NOT EXISTS idx_std_moist_action_code
    ON dws.std_corn_grain_moisture (action_code)
    WHERE action_code IS NOT NULL;

-- ── GIN: containment / key existence on JSONB documents ──
CREATE INDEX IF NOT EXISTS idx_std_moist_condition_gin
    ON dws.std_corn_grain_moisture USING GIN (condition jsonb_path_ops);

CREATE INDEX IF NOT EXISTS idx_std_moist_scope_gin
    ON dws.std_corn_grain_moisture USING GIN (scope jsonb_path_ops);

CREATE INDEX IF NOT EXISTS idx_std_moist_action_gin
    ON dws.std_corn_grain_moisture USING GIN (action jsonb_path_ops);

CREATE INDEX IF NOT EXISTS idx_kg_node_meta_gin
    ON ods.kg_node USING GIN (meta jsonb_path_ops);

CREATE INDEX IF NOT EXISTS idx_crop_traits_gin
    ON ods.crop USING GIN (variety_traits jsonb_path_ops);

CREATE INDEX IF NOT EXISTS idx_match_log_metrics_gin
    ON ads.standard_match_log USING GIN (metrics jsonb_path_ops);

CREATE INDEX IF NOT EXISTS idx_decision_action_gin
    ON ads.decision_event USING GIN (action jsonb_path_ops);

-- ── Shape guards (object, not scalar/array) ──
DO $$
BEGIN
    ALTER TABLE dws.std_corn_grain_moisture
        ADD CONSTRAINT std_moist_condition_object_chk
        CHECK (jsonb_typeof(condition) = 'object');
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;

DO $$
BEGIN
    ALTER TABLE dws.std_corn_grain_moisture
        ADD CONSTRAINT std_moist_action_object_chk
        CHECK (jsonb_typeof(action) = 'object');
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;

DO $$
BEGIN
    ALTER TABLE dws.std_corn_grain_moisture
        ADD CONSTRAINT std_moist_scope_object_chk
        CHECK (jsonb_typeof(scope) = 'object');
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;

-- ── Core matcher: evaluate rule.condition against a metrics jsonb document ──
-- Supports per-field: min / max / lt / lte / gt / gte (AND across fields)
CREATE OR REPLACE FUNCTION dws.metric_satisfies(p_condition jsonb, p_metrics jsonb)
RETURNS boolean
LANGUAGE plpgsql
IMMUTABLE
STRICT
AS $$
DECLARE
    field text;
    spec jsonb;
    val double precision;
BEGIN
    IF p_condition IS NULL OR p_condition = '{}'::jsonb THEN
        RETURN true;
    END IF;
    IF jsonb_typeof(p_condition) <> 'object' OR jsonb_typeof(p_metrics) <> 'object' THEN
        RETURN false;
    END IF;

    FOR field, spec IN SELECT * FROM jsonb_each(p_condition)
    LOOP
        IF jsonb_typeof(spec) <> 'object' THEN
            RETURN false;
        END IF;
        IF NOT (p_metrics ? field) OR jsonb_typeof(p_metrics -> field) = 'null' THEN
            RETURN false;
        END IF;
        val := (p_metrics ->> field)::double precision;

        IF spec ? 'min' AND val < (spec ->> 'min')::double precision THEN
            RETURN false;
        END IF;
        IF spec ? 'max' AND val > (spec ->> 'max')::double precision THEN
            RETURN false;
        END IF;
        IF spec ? 'lt' AND val >= (spec ->> 'lt')::double precision THEN
            RETURN false;
        END IF;
        IF spec ? 'lte' AND val > (spec ->> 'lte')::double precision THEN
            RETURN false;
        END IF;
        IF spec ? 'gt' AND val <= (spec ->> 'gt')::double precision THEN
            RETURN false;
        END IF;
        IF spec ? 'gte' AND val < (spec ->> 'gte')::double precision THEN
            RETURN false;
        END IF;
    END LOOP;
    RETURN true;
END;
$$;

CREATE OR REPLACE FUNCTION dws.scope_satisfies(p_scope jsonb, p_context jsonb)
RETURNS boolean
LANGUAGE plpgsql
IMMUTABLE
AS $$
DECLARE
    plot_ids jsonb;
    irr_types jsonb;
BEGIN
    IF p_scope IS NULL OR p_scope = '{}'::jsonb THEN
        RETURN true;
    END IF;
    IF jsonb_typeof(p_scope) <> 'object' THEN
        RETURN false;
    END IF;

    plot_ids := p_scope -> 'plot_ids';
    IF plot_ids IS NOT NULL AND jsonb_typeof(plot_ids) = 'array' THEN
        IF p_context ->> 'plot_id' IS NULL
           OR NOT (plot_ids @> to_jsonb(p_context ->> 'plot_id')) THEN
            RETURN false;
        END IF;
    END IF;

    irr_types := p_scope -> 'irrigation_type';
    IF irr_types IS NOT NULL AND jsonb_typeof(irr_types) = 'array' THEN
        IF p_context ->> 'irrigation_type' IS NULL THEN
            RETURN false;
        END IF;
        IF NOT (irr_types @> to_jsonb((p_context ->> 'irrigation_type')::int)) THEN
            RETURN false;
        END IF;
    END IF;

    RETURN true;
END;
$$;

COMMENT ON FUNCTION dws.metric_satisfies(jsonb, jsonb) IS
    'Rule condition matcher — JSON predicates evaluated inside Postgres';
COMMENT ON FUNCTION dws.scope_satisfies(jsonb, jsonb) IS
    'Rule scope filter (plot_ids, irrigation_type arrays) inside Postgres';

-- ── Readable NORM bounds (answer: 籽粒/VE soil moisture range) ──
CREATE OR REPLACE VIEW dws.v_moisture_norm AS
SELECT
    r.rule_id,
    r.stage_code,
    r.rule_name,
    r.cond_soil_moisture_min AS soil_moisture_min,
    r.cond_soil_moisture_max AS soil_moisture_max,
    r.cond_soil_moisture_lt  AS soil_moisture_lt,
    r.human_hint,
    r.condition,
    r.action
FROM dws.std_corn_grain_moisture r
WHERE r.rule_type = 'NORM'
  AND r.is_active = true;

COMMENT ON VIEW dws.v_moisture_norm IS
    'Active NORM rules with soil_moisture bounds extracted from condition JSONB';

-- ── KG path → moisture NORM via recursive tree + stage_link ──
CREATE OR REPLACE VIEW dws.v_kg_stage_moisture_norm AS
SELECT
    u.node_id AS use_node_id,
    u.node_name AS use_name,
    u.node_code AS use_code,
    m.node_id AS mgmt_node_id,
    m.node_code AS mgmt_stage_code,
    m.node_name AS mgmt_stage_name,
    ms.node_id AS moisture_node_id,
    ms.node_code AS moisture_stage_code,
    ms.node_name AS moisture_stage_name,
    n.rule_id,
    n.soil_moisture_min,
    n.soil_moisture_max,
    n.human_hint
FROM ods.kg_node u
JOIN ods.kg_node m
  ON m.parent_id = u.node_id AND m.node_type = 'mgmt_stage'
JOIN ods.kg_node ms
  ON ms.parent_id = m.node_id AND ms.node_type = 'moisture_stage'
JOIN dws.v_moisture_norm n
  ON n.stage_code = ms.node_code
WHERE u.node_type = 'use';

COMMENT ON VIEW dws.v_kg_stage_moisture_norm IS
    '图谱路径：用途 → S管理期 → 墒情子阶段 → NORM 湿度上下限（JSONB 展开）';

-- ── Plot context as single jsonb document (for matcher / APIs) ──
CREATE OR REPLACE VIEW mock_tsdb.v_plot_context_json AS
SELECT
    plot_id,
    jsonb_build_object(
        'plot_id', plot_id,
        'plot_name', plot_name,
        'soil_texture', soil_texture,
        'irrigation_type', irrigation_type,
        'crop_id', crop_id,
        'crop_instance_id', crop_instance_id,
        'sow_date', sow_date,
        'current_stage', current_stage,
        'soil_moisture', soil_moisture,
        'soil_temp', soil_temp,
        'soil_ec', soil_ec,
        'rain_mm_24h', rain_mm_24h,
        'rain_days_forecast', rain_days_forecast,
        'observed_at', observed_at
    ) AS context
FROM mock_tsdb.v_plot_context;

COMMENT ON VIEW mock_tsdb.v_plot_context_json IS
    'Same plot context as one JSONB document for scope/metric matching';
