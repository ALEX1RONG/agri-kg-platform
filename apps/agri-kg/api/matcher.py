# Purpose: standard-rule matcher — plot or scenario match inside Postgres JSONB.
# Module: apps.agri_kg.api
# Public: run_match, run_scenario_match, list_match_options, match_condition

from __future__ import annotations

import json
import re
import uuid
from typing import Any

import asyncpg

from config import CROP_STD_TABLE
from db import get_pool

# Catalog-registered standard table names only (SQL identifier whitelist)
_STD_TABLE_PATTERN = re.compile(r"^std_[a-z0-9_]+$")


def _metric_value(metrics: dict[str, Any], field: str) -> float | int | None:
    return metrics.get(field)


def _check_bound(value: float | int, spec: dict[str, Any]) -> bool:
    """Single-field predicate: min/max/lt/lte/gt/gte."""
    if "min" in spec and value < spec["min"]:
        return False
    if "max" in spec and value > spec["max"]:
        return False
    if "lt" in spec and value >= spec["lt"]:
        return False
    if "lte" in spec and value > spec["lte"]:
        return False
    if "gt" in spec and value <= spec["gt"]:
        return False
    if "gte" in spec and value < spec["gte"]:
        return False
    return True


def match_condition(condition: dict[str, Any], metrics: dict[str, Any]) -> bool:
    """Python mirror of dws.metric_satisfies — kept for tests / offline checks."""
    if not condition:
        return True
    for field, spec in condition.items():
        value = _metric_value(metrics, field)
        if value is None:
            return False
        if not isinstance(spec, dict):
            return False
        if not _check_bound(value, spec):
            return False
    return True


def match_scope(scope: dict[str, Any], context: dict[str, Any]) -> bool:
    """Python mirror of dws.scope_satisfies."""
    if not scope:
        return True
    plot_ids = scope.get("plot_ids")
    if plot_ids and context.get("plot_id") not in plot_ids:
        return False
    irr_types = scope.get("irrigation_type")
    if irr_types and context.get("irrigation_type") not in irr_types:
        return False
    return True


async def resolve_stage(conn: asyncpg.Connection, crop_id: str, sow_date) -> str | None:
    """Infer stage from sow-date window rules in ods.crop_stage_rules."""
    row = await conn.fetchrow(
        """
        SELECT stage_code
        FROM ods.crop_stage_rules
        WHERE crop_id = $1
          AND stage_kind = 'moisture'
          AND (CURRENT_DATE - $2::date) BETWEEN day_window_start AND day_window_end
        ORDER BY day_window_start
        LIMIT 1
        """,
        crop_id,
        sow_date,
    )
    return row["stage_code"] if row else None


async def load_plot_context(conn: asyncpg.Connection, plot_id: str) -> dict[str, Any] | None:
    row = await conn.fetchrow(
        "SELECT * FROM mock_tsdb.v_plot_context WHERE plot_id = $1",
        plot_id,
    )
    if not row:
        return None
    return dict(row)


async def _resolve_std_table(conn: asyncpg.Connection, crop_id: str) -> str | None:
    row = await conn.fetchrow(
        """
        SELECT table_name FROM dws.standard_catalog
        WHERE crop_id = $1 AND status = 'ACTIVE'
        """,
        crop_id,
    )
    if row and _STD_TABLE_PATTERN.match(row["table_name"]):
        return row["table_name"]
    fallback = CROP_STD_TABLE.get(crop_id)
    if fallback and _STD_TABLE_PATTERN.match(fallback):
        return fallback
    return None


async def fetch_matching_rules(
    conn: asyncpg.Connection,
    crop_id: str,
    stage_code: str,
    metrics: dict[str, Any],
    context: dict[str, Any],
) -> list[asyncpg.Record]:
    """Match NORM/ADVICE/ALERT inside Postgres via JSONB functions."""
    table_name = await _resolve_std_table(conn, crop_id)
    if not table_name:
        return []

    # table_name whitelist-checked; pass Python dicts for jsonb (codec encodes once)
    query = f"""
        SELECT rule_id, rule_type, stage_code, rule_name, scope, condition, action,
               priority, confidence_weight,
               human_hint, action_code,
               cond_soil_moisture_min, cond_soil_moisture_max
        FROM dws.{table_name} r
        WHERE r.stage_code = $1
          AND r.is_active = true
          AND dws.scope_satisfies(r.scope, $2::jsonb)
          AND dws.metric_satisfies(r.condition, $3::jsonb)
        ORDER BY r.priority DESC, r.confidence_weight DESC
    """
    scope_ctx = {
        "plot_id": context.get("plot_id"),
        "irrigation_type": context.get("irrigation_type"),
    }
    return await conn.fetch(query, stage_code, scope_ctx, metrics)


async def run_match(plot_id: str) -> dict[str, Any]:
    pool = await get_pool()
    async with pool.acquire() as conn:
        context = await load_plot_context(conn, plot_id)
        if not context:
            return {"error": "plot_not_found", "plot_id": plot_id}

        stage = context.get("current_stage")
        if not stage and context.get("sow_date"):
            stage = await resolve_stage(conn, context["crop_id"], context["sow_date"])
        if not stage:
            return {"error": "stage_unknown", "plot_id": plot_id}

        metrics = {
            "soil_moisture": context.get("soil_moisture"),
            "soil_temp": context.get("soil_temp"),
            "soil_ec": context.get("soil_ec"),
            "rain_mm_24h": context.get("rain_mm_24h"),
            "rain_days_forecast": context.get("rain_days_forecast"),
        }

        rules = await fetch_matching_rules(
            conn, context["crop_id"], stage, metrics, context
        )
        matched: dict[str, list[dict[str, Any]]] = {
            "NORM": [],
            "ADVICE": [],
            "ALERT": [],
        }

        for rule in rules:
            action = rule["action"] or {}
            if isinstance(action, str):
                action = json.loads(action)
            item = {
                "rule_id": rule["rule_id"],
                "rule_name": rule["rule_name"],
                "action": action,
                "confidence_weight": rule["confidence_weight"],
            }
            matched[rule["rule_type"]].append(item)

            await conn.execute(
                """
                INSERT INTO ads.standard_match_log
                    (plot_id, crop_id, stage_code, rule_id, rule_type, metrics)
                VALUES ($1, $2, $3, $4, $5, $6::jsonb)
                """,
                plot_id,
                context["crop_id"],
                stage,
                rule["rule_id"],
                rule["rule_type"],
                metrics,
            )

        primary = None
        event_type = "NO_MATCH"
        if matched["ALERT"]:
            primary = matched["ALERT"][0]
            event_type = "ALERT"
        elif matched["ADVICE"]:
            primary = matched["ADVICE"][0]
            event_type = "ADVICE"
        elif matched["NORM"]:
            primary = matched["NORM"][0]
            event_type = "NORM"

        event_id = f"EVT_{plot_id}_{uuid.uuid4().hex[:8]}"
        if primary:
            await conn.execute(
                """
                INSERT INTO ads.decision_event
                    (event_id, plot_id, crop_id, crop_stage, event_type, reason, action, matched_rules)
                VALUES ($1, $2, $3, $4, $5, $6, $7::jsonb, $8::jsonb)
                """,
                event_id,
                plot_id,
                context["crop_id"],
                stage,
                event_type,
                primary["rule_name"],
                primary["action"],
                matched,
            )

        return {
            "event_id": event_id if primary else None,
            "plot_id": plot_id,
            "crop_id": context["crop_id"],
            "stage_code": stage,
            "metrics": metrics,
            "matched": matched,
            "primary_action": primary["action"] if primary else None,
            "llm_hint": (
                "请基于 primary_action.human_hint 润色输出，禁止编造新农艺措施。"
                if primary
                else "无命中规则，请提示检查标准库或传感器数据。"
            ),
        }


def _rule_action(rule: asyncpg.Record) -> dict[str, Any]:
    action = rule["action"] or {}
    if isinstance(action, str):
        action = json.loads(action)
    return action if isinstance(action, dict) else {}


def _group_matched(rules: list[asyncpg.Record]) -> dict[str, list[dict[str, Any]]]:
    matched: dict[str, list[dict[str, Any]]] = {"NORM": [], "ADVICE": [], "ALERT": []}
    for rule in rules:
        matched[rule["rule_type"]].append(
            {
                "rule_id": rule["rule_id"],
                "rule_name": rule["rule_name"],
                "action": _rule_action(rule),
                "condition": rule["condition"] if isinstance(rule["condition"], dict) else {},
                "confidence_weight": rule["confidence_weight"],
            }
        )
    return matched


def _fitness_from_matched(matched: dict[str, list[dict[str, Any]]]) -> dict[str, Any]:
    """Whether env metrics meet the stage NORM band (alerts override)."""
    if matched["ALERT"]:
        primary = matched["ALERT"][0]
        return {
            "fits": False,
            "status": "ALERT",
            "summary": "当前温湿度不满足该生长阶段要求（触达告警）",
            "primary_action": primary["action"],
        }
    if matched["NORM"]:
        primary = matched["NORM"][0]
        advice = matched["ADVICE"][0] if matched["ADVICE"] else None
        return {
            "fits": True,
            "status": "NORM",
            "summary": "自然环境符合当前生长阶段标准",
            "primary_action": primary["action"],
            "advice_action": advice["action"] if advice else None,
        }
    if matched["ADVICE"]:
        primary = matched["ADVICE"][0]
        return {
            "fits": False,
            "status": "ADVICE",
            "summary": "偏离适宜区间，建议采取农艺措施",
            "primary_action": primary["action"],
        }
    return {
        "fits": False,
        "status": "NO_MATCH",
        "summary": "未命中标准规则，请检查阶段或参数是否在知识库覆盖范围内",
        "primary_action": None,
    }


async def _resolve_use_code(conn: asyncpg.Connection, crop_id: str) -> str | None:
    row = await conn.fetchrow(
        "SELECT use_code FROM ods.crop WHERE crop_id = $1",
        crop_id,
    )
    if row and row["use_code"]:
        return row["use_code"]
    if crop_id.startswith("CORN_"):
        return crop_id.replace("CORN_", "", 1)
    return None


async def fetch_stage_tasks(
    conn: asyncpg.Connection,
    use_code: str,
    stage_code: str,
) -> list[dict[str, Any]]:
    """Tasks via moisture→mgmt stage_link, or direct mgmt stage (sunflower/rice)."""
    rows = await conn.fetch(
        """
        SELECT t.task_id, t.task_name, t.stage_code AS mgmt_stage,
               t.time_window, t.execution_std, t.defense_purpose, t.sort_order,
               l.link_note
        FROM ods.stage_link l
        JOIN ods.mgmt_task t
          ON t.use_code = l.use_code AND t.stage_code = l.mgmt_stage_code
        WHERE l.use_code = $1
          AND l.moisture_stage_code = $2
        ORDER BY t.sort_order, t.task_id
        """,
        use_code,
        stage_code,
    )
    if rows:
        return [dict(r) for r in rows]
    rows = await conn.fetch(
        """
        SELECT task_id, task_name, stage_code AS mgmt_stage,
               time_window, execution_std, defense_purpose, sort_order,
               NULL::text AS link_note
        FROM ods.mgmt_task
        WHERE use_code = $1 AND stage_code = $2
        ORDER BY sort_order, task_id
        """,
        use_code,
        stage_code,
    )
    return [dict(r) for r in rows]


async def fetch_stage_norms(
    conn: asyncpg.Connection,
    crop_id: str,
    stage_code: str,
) -> list[dict[str, Any]]:
    """Active NORM rows for the stage (expected bands, not filtered by metrics)."""
    table_name = await _resolve_std_table(conn, crop_id)
    if not table_name:
        return []
    rows = await conn.fetch(
        f"""
        SELECT rule_id, rule_name, condition, action
        FROM dws.{table_name}
        WHERE stage_code = $1 AND rule_type = 'NORM' AND is_active = true
        ORDER BY priority DESC
        """,
        stage_code,
    )
    out = []
    for r in rows:
        cond = r["condition"] if isinstance(r["condition"], dict) else {}
        out.append(
            {
                "rule_id": r["rule_id"],
                "rule_name": r["rule_name"],
                "condition": cond,
                "action": _rule_action(r),
            }
        )
    return out


async def list_match_options() -> dict[str, Any]:
    """Crop roots + use-seeds; moisture stages when catalog exists, else mgmt S*."""
    pool = await get_pool()
    async with pool.acquire() as conn:
        roots = await conn.fetch(
            """
            SELECT node_id, node_name
            FROM ods.kg_node
            WHERE node_type = 'crop' AND parent_id IS NULL
            ORDER BY sort_order, node_id
            """
        )
        seeds = await conn.fetch(
            """
            SELECT
                c.crop_id, c.crop_name, c.variety, c.use_code, c.parent_crop_id,
                sc.table_name
            FROM ods.crop c
            LEFT JOIN dws.standard_catalog sc
              ON sc.crop_id = c.crop_id AND sc.status = 'ACTIVE'
            WHERE c.use_code IS NOT NULL
              AND c.parent_crop_id IS NOT NULL
            ORDER BY c.parent_crop_id,
                     CASE c.use_code
                       WHEN 'GRAIN' THEN 1 WHEN 'SILAGE' THEN 2 WHEN 'FRESH' THEN 3
                       WHEN 'FOOD' THEN 1 WHEN 'OIL' THEN 2 WHEN 'MID' THEN 1
                       ELSE 9
                     END,
                     c.crop_id
            """
        )
        moisture = await conn.fetch(
            """
            SELECT crop_id, stage_code, stage_name, day_window_start, day_window_end,
                   temp_min, temp_max
            FROM ods.crop_stage_rules
            WHERE stage_kind = 'moisture'
            ORDER BY crop_id, day_window_start NULLS LAST, stage_code
            """
        )
        mgmt = await conn.fetch(
            """
            SELECT crop_id, stage_code, stage_name, day_window_start, day_window_end,
                   temp_min, temp_max
            FROM ods.crop_stage_rules
            WHERE stage_kind = 'mgmt'
            ORDER BY crop_id, day_window_start NULLS LAST, stage_code
            """
        )
        by_moist: dict[str, list[dict[str, Any]]] = {}
        for s in moisture:
            lst = by_moist.setdefault(s["crop_id"], [])
            lst.append(
                {
                    "ord": len(lst) + 1,
                    "stage_code": s["stage_code"],
                    "stage_name": s["stage_name"],
                    "day_window_start": s["day_window_start"],
                    "day_window_end": s["day_window_end"],
                    "temp_min": s["temp_min"],
                    "temp_max": s["temp_max"],
                }
            )
        by_mgmt: dict[str, list[dict[str, Any]]] = {}
        for s in mgmt:
            lst = by_mgmt.setdefault(s["crop_id"], [])
            lst.append(
                {
                    "ord": len(lst),
                    "stage_code": s["stage_code"],
                    "stage_name": s["stage_name"],
                    "day_window_start": s["day_window_start"],
                    "day_window_end": s["day_window_end"],
                    "temp_min": s["temp_min"],
                    "temp_max": s["temp_max"],
                }
            )
        return {
            "roots": [
                {"node_id": "ALL", "node_name": "所有种子"},
                *[
                    {"node_id": r["node_id"], "node_name": r["node_name"]}
                    for r in roots
                ],
            ],
            "seeds": [
                {
                    "crop_id": r["crop_id"],
                    "label": r["variety"] or r["crop_name"],
                    "crop_name": r["crop_name"],
                    "use_code": r["use_code"],
                    "parent_crop_id": r["parent_crop_id"],
                    "has_standard": bool(r["table_name"]),
                    "stages": (
                        by_moist.get(r["crop_id"])
                        or by_mgmt.get(r["crop_id"])
                        or []
                    ),
                }
                for r in seeds
            ],
        }


async def run_scenario_match(
    crop_id: str,
    stage_code: str,
    metrics: dict[str, Any],
    irrigation_type: int | None = 1,
) -> dict[str, Any]:
    """Match env vs moisture standards (corn) or return mgmt-stage tasks (others)."""
    pool = await get_pool()
    async with pool.acquire() as conn:
        crop = await conn.fetchrow(
            "SELECT crop_id, use_code, variety, crop_name FROM ods.crop WHERE crop_id = $1",
            crop_id,
        )
        if not crop:
            return {"error": "crop_not_found", "crop_id": crop_id}

        use_code = crop["use_code"] or await _resolve_use_code(conn, crop_id)
        clean_metrics = {k: v for k, v in metrics.items() if v is not None}
        table_name = await _resolve_std_table(conn, crop_id)

        if table_name:
            context = {
                "crop_id": crop_id,
                "irrigation_type": irrigation_type,
                "plot_id": None,
            }
            rules = await fetch_matching_rules(
                conn, crop_id, stage_code, clean_metrics, context
            )
            matched = _group_matched(rules)
            fitness = _fitness_from_matched(matched)
            norms = await fetch_stage_norms(conn, crop_id, stage_code)
            tasks = (
                await fetch_stage_tasks(conn, use_code or "", stage_code)
                if use_code
                else []
            )
            return {
                "crop_id": crop_id,
                "use_code": use_code,
                "stage_code": stage_code,
                "metrics": clean_metrics,
                "fits": fitness["fits"],
                "status": fitness["status"],
                "summary": fitness["summary"],
                "primary_action": fitness.get("primary_action"),
                "advice_action": fitness.get("advice_action"),
                "stage_norms": norms,
                "matched": matched,
                "tasks": tasks,
                "mgmt_stage": tasks[0]["mgmt_stage"] if tasks else None,
            }

        # No moisture catalog — management-stage task list (sunflower / rice)
        stage = await conn.fetchrow(
            """
            SELECT stage_code, stage_name
            FROM ods.crop_stage_rules
            WHERE crop_id = $1 AND stage_code = $2 AND stage_kind = 'mgmt'
            """,
            crop_id,
            stage_code,
        )
        if not stage:
            return {"error": "stage_unknown", "crop_id": crop_id, "stage_code": stage_code}

        tasks = (
            await fetch_stage_tasks(conn, use_code or "", stage_code) if use_code else []
        )
        label = crop["variety"] or crop["crop_name"] or crop_id
        summary = f"「{label} · {stage['stage_name']}」管理阶段任务（无墒情标准库，按图谱农事清单匹配）"
        return {
            "crop_id": crop_id,
            "use_code": use_code,
            "stage_code": stage_code,
            "metrics": clean_metrics,
            "fits": True,
            "status": "NORM",
            "summary": summary,
            "primary_action": {
                "human_hint": summary,
                "action_code": "MGMT_TASKS",
                "status": "ok",
            },
            "advice_action": None,
            "stage_norms": [],
            "matched": {"NORM": [], "ADVICE": [], "ALERT": []},
            "tasks": tasks,
            "mgmt_stage": stage_code,
        }
