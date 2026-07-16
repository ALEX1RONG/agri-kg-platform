# Purpose: knowledge-graph viz payload from ods.kg_node (+ tasks / moisture norms).
# Module: apps.agri_kg.api.viz_graph
# Public: build_taxonomy_graph, build_all_seeds_graph, build_crop_graph, fetch_overview

from __future__ import annotations

import re
from collections import defaultdict
from typing import Any

import asyncpg

from config import CROP_STD_TABLE

_STD_TABLE_PATTERN = re.compile(r"^std_[a-z0-9_]+$")

RULE_COLORS = {
    "NORM": {"background": "#64748b", "border": "#475569"},
    "ADVICE": {"background": "#eab308", "border": "#ca8a04"},
    "ALERT": {"background": "#ef4444", "border": "#dc2626"},
}

NODE_GROUPS = {
    "crop": {
        "shape": "box",
        "color": {"background": "#22c55e", "border": "#16a34a"},
        "font": {"color": "#052e16"},
    },
    "use": {
        "shape": "box",
        "color": {"background": "#14b8a6", "border": "#0d9488"},
        "font": {"color": "#042f2e"},
    },
    "mgmt_stage": {
        "shape": "ellipse",
        "color": {"background": "#3b82f6", "border": "#2563eb"},
        "font": {"color": "#fff"},
    },
    "moisture_stage": {
        "shape": "ellipse",
        "color": {"background": "#6366f1", "border": "#4f46e5"},
        "font": {"color": "#fff"},
    },
    "task": {
        "shape": "box",
        "size": 14,
        "color": {"background": "#475569", "border": "#334155"},
        "font": {"color": "#e2e8f0", "size": 10},
    },
}


async def _resolve_std_table(conn: asyncpg.Connection, crop_id: str) -> str | None:
    row = await conn.fetchrow(
        "SELECT table_name FROM dws.standard_catalog WHERE crop_id = $1 AND status = 'ACTIVE'",
        crop_id,
    )
    if row:
        name = row["table_name"]
        if _STD_TABLE_PATTERN.match(name):
            return name
    fallback = CROP_STD_TABLE.get(crop_id)
    if fallback and _STD_TABLE_PATTERN.match(fallback):
        return fallback
    return None


def _style_node(node_type: str, label: str, title: str, node_id: str) -> dict[str, Any]:
    base = NODE_GROUPS.get(node_type, NODE_GROUPS["mgmt_stage"])
    return {
        "id": node_id,
        "label": label,
        "group": node_type,
        "title": title,
        **base,
    }


def _stage_sort_key(node_code: str, sort_order: int | None) -> tuple[int, str]:
    """Order S0–S9 ahead of lexical fallback."""
    if node_code and node_code.startswith("S") and node_code[1:].isdigit():
        return (int(node_code[1:]), node_code)
    return (sort_order if sort_order is not None else 999, node_code or "")


async def build_taxonomy_graph(conn: asyncpg.Connection, root_id: str = "CORN") -> dict[str, Any]:
    """Build graph for any crop root (CORN / SUNFLOWER / RICE) from kg_node + tasks."""
    root = await conn.fetchrow("SELECT node_id FROM ods.kg_node WHERE node_id = $1", root_id)
    if not root:
        return {"error": "node_not_found", "node_id": root_id}

    tree_rows = await conn.fetch(
        """
        WITH RECURSIVE tree AS (
            SELECT * FROM ods.kg_node WHERE node_id = $1
            UNION ALL
            SELECT n.* FROM ods.kg_node n
            INNER JOIN tree t ON n.parent_id = t.node_id
        )
        SELECT * FROM tree ORDER BY sort_order, node_id
        """,
        root_id,
    )

    nodes: list[dict[str, Any]] = []
    edges: list[dict[str, Any]] = []
    node_ids = {r["node_id"] for r in tree_rows}
    by_parent: dict[str, list[asyncpg.Record]] = defaultdict(list)

    for row in tree_rows:
        if row["node_type"] == "moisture_branch":
            continue
        code = row["node_code"] or ""
        label = f"{code}\n{row['node_name']}" if code else row["node_name"]
        meta = row["meta"] if isinstance(row["meta"], dict) else {}
        phenology = meta.get("phenology") or meta.get("monitor_stage") or ""
        title = row["folder_path"] or row["node_name"]
        if phenology:
            title = f"{title}\n{phenology}"
        nodes.append(_style_node(row["node_type"], label, title, row["node_id"]))
        if row["parent_id"] and row["parent_id"] != "CORN_GRAIN_MOISTURE":
            edges.append({"from": row["parent_id"], "to": row["node_id"], "label": ""})
        if row["parent_id"]:
            by_parent[row["parent_id"]].append(row)

    # S0→S1→… dashed chain inside each use (corn / sunflower / rice)
    for use in (r for r in tree_rows if r["node_type"] == "use"):
        stages = [
            c
            for c in by_parent.get(use["node_id"], [])
            if c["node_type"] == "mgmt_stage"
        ]
        stages.sort(key=lambda r: _stage_sort_key(r["node_code"] or "", r["sort_order"]))
        prev = None
        for st in stages:
            if prev:
                edges.append(
                    {
                        "from": prev,
                        "to": st["node_id"],
                        "label": "→",
                        "dashes": True,
                        "color": {"color": "#475569"},
                    }
                )
            prev = st["node_id"]

    # Attach mgmt_task under each use's S* node: {use_node_id}_{stage_code}
    use_codes = [r["node_code"] for r in tree_rows if r["node_type"] == "use" and r["node_code"]]
    use_by_code = {
        r["node_code"]: r["node_id"]
        for r in tree_rows
        if r["node_type"] == "use" and r["node_code"]
    }
    if use_codes:
        tasks = await conn.fetch(
            """
            SELECT task_id, use_code, stage_code, task_name, time_window, execution_std
            FROM ods.mgmt_task
            WHERE use_code = ANY($1::text[])
            ORDER BY use_code, stage_code, sort_order
            """,
            use_codes,
        )
        for task in tasks:
            use_node = use_by_code.get(task["use_code"])
            if not use_node:
                continue
            stage_node = f"{use_node}_{task['stage_code']}"
            if stage_node not in node_ids:
                continue
            tid = f"task:{task['task_id']}"
            hint = task["time_window"] or ""
            title = task["task_name"]
            if hint:
                title = f"{title}\n窗口: {hint}"
            if task["execution_std"]:
                title = f"{title}\n{str(task['execution_std'])[:240]}"
            nodes.append(_style_node("task", task["task_name"][:12], title, tid))
            edges.append({"from": stage_node, "to": tid, "label": "任务"})

    # Moisture norms hang under MOIST_* when catalog exists (corn today)
    catalog_crop = None
    for r in tree_rows:
        if r["node_type"] != "use":
            continue
        if await _resolve_std_table(conn, r["node_id"]):
            catalog_crop = r["node_id"]
            break
    if catalog_crop is None:
        for candidate in ("CORN_GRAIN", root_id):
            if await _resolve_std_table(conn, candidate):
                catalog_crop = candidate
                break

    table_name = await _resolve_std_table(conn, catalog_crop) if catalog_crop else None
    rules: list[asyncpg.Record] = []
    if table_name and any(n.startswith("MOIST_") for n in node_ids):
        rules = await conn.fetch(
            f"""
            SELECT rule_id, rule_type, stage_code, rule_name, condition, action,
                   priority, confidence_weight, is_active
            FROM dws.{table_name}
            ORDER BY stage_code, rule_type, priority DESC
            """
        )
        for rule in rules:
            moist_node = f"MOIST_{rule['stage_code']}"
            if moist_node not in node_ids:
                continue
            rule_node = f"rule:{rule['rule_id']}"
            colors = RULE_COLORS.get(rule["rule_type"], RULE_COLORS["NORM"])
            cond = rule["condition"] or {}
            action = rule["action"] or {}
            hint = action.get("human_hint", "") if isinstance(action, dict) else ""
            nodes.append(
                {
                    "id": rule_node,
                    "label": f"{rule['rule_type']}\n{rule['rule_name'][:8]}",
                    "group": rule["rule_type"],
                    "title": f"{rule['rule_name']}\n条件: {cond}\n{hint}",
                    "color": colors,
                    "shape": "dot",
                    "size": 20 if rule["rule_type"] == "ALERT" else 16,
                    "font": {
                        "color": "#ffffff" if rule["rule_type"] == "ALERT" else "#1e293b",
                        "size": 10,
                    },
                    "opacity": 0.45 if not rule["is_active"] else 1.0,
                }
            )
            edges.append(
                {
                    "from": moist_node,
                    "to": rule_node,
                    "label": rule["rule_type"],
                    "dashes": rule["rule_type"] == "ADVICE",
                }
            )

    mgmt_count = sum(1 for r in tree_rows if r["node_type"] == "mgmt_stage")
    moist_count = sum(1 for r in tree_rows if r["node_type"] == "moisture_stage")
    task_count = sum(1 for n in nodes if n.get("group") == "task")

    return {
        "root_id": root_id,
        "table_name": table_name,
        "nodes": nodes,
        "edges": edges,
        "stats": {
            "uses": sum(1 for r in tree_rows if r["node_type"] == "use"),
            "mgmt_stages": mgmt_count,
            "moisture_stages": moist_count,
            "tasks": task_count,
            "rules": len(rules),
            "norm": sum(1 for r in rules if r["rule_type"] == "NORM"),
            "advice": sum(1 for r in rules if r["rule_type"] == "ADVICE"),
            "alert": sum(1 for r in rules if r["rule_type"] == "ALERT"),
        },
    }


async def build_all_seeds_graph(conn: asyncpg.Connection) -> dict[str, Any]:
    """Union all crop roots under a virtual hub node「所有种子」."""
    crop_roots = await conn.fetch(
        """
        SELECT node_id, node_name
        FROM ods.kg_node
        WHERE node_type = 'crop' AND parent_id IS NULL
        ORDER BY sort_order, node_id
        """
    )
    hub = _style_node("crop", "所有种子", "玉米 / 向日葵 / 水稻 合并图谱", "ALL")
    # Hub slightly larger so it reads as the composition root
    hub["font"] = {**(hub.get("font") or {}), "size": 16, "color": "#052e16"}

    nodes: list[dict[str, Any]] = [hub]
    edges: list[dict[str, Any]] = []
    seen: set[str] = {"ALL"}
    stats = {
        "uses": 0,
        "mgmt_stages": 0,
        "moisture_stages": 0,
        "tasks": 0,
        "rules": 0,
        "norm": 0,
        "advice": 0,
        "alert": 0,
    }

    for crop in crop_roots:
        part = await build_taxonomy_graph(conn, crop["node_id"])
        if part.get("error"):
            continue
        for n in part.get("nodes") or []:
            nid = n.get("id")
            if not nid or nid in seen:
                continue
            seen.add(nid)
            nodes.append(n)
        for e in part.get("edges") or []:
            edges.append(e)
        edges.append({"from": "ALL", "to": crop["node_id"], "label": ""})
        for key in stats:
            stats[key] += int((part.get("stats") or {}).get(key) or 0)

    return {
        "root_id": "ALL",
        "table_name": None,
        "nodes": nodes,
        "edges": edges,
        "stats": stats,
    }


async def build_crop_graph(conn: asyncpg.Connection, crop_id: str) -> dict[str, Any]:
    """crop_id may be ALL, a crop root (CORN), or a use node (CORN_GRAIN)."""
    if crop_id in {"ALL", "ALL_SEEDS", "所有种子"}:
        return await build_all_seeds_graph(conn)

    node = await conn.fetchrow("SELECT node_id FROM ods.kg_node WHERE node_id = $1", crop_id)
    if node:
        return await build_taxonomy_graph(conn, crop_id)
    use_node = await conn.fetchrow(
        "SELECT node_id FROM ods.kg_node WHERE node_id = $1 OR node_code = $2",
        crop_id,
        crop_id.split("_", 1)[-1] if "_" in crop_id else crop_id,
    )
    if use_node:
        return await build_taxonomy_graph(conn, use_node["node_id"])
    return {"error": "node_not_found", "node_id": crop_id}


async def fetch_overview(conn: asyncpg.Connection) -> dict[str, Any]:
    graph_views = await conn.fetch(
        """
        SELECT node_id, node_name, node_type, folder_path, sort_order
        FROM ods.kg_node
        WHERE node_type IN ('crop', 'use')
        ORDER BY sort_order, node_id
        """
    )
    crops = await conn.fetch(
        """
        SELECT crop_id, crop_name, variety, use_code, parent_crop_id
        FROM ods.crop
        WHERE use_code IS NOT NULL
        ORDER BY crop_id
        """
    )
    plots = await conn.fetch(
        """
        SELECT plot_id, plot_name, crop_id, current_stage, soil_moisture, soil_temp, observed_at
        FROM mock_tsdb.v_plot_context
        ORDER BY plot_id
        """
    )
    recent = await conn.fetch(
        """
        SELECT event_id, plot_id, crop_id, crop_stage, event_type, reason, event_ts
        FROM ads.decision_event
        ORDER BY event_ts DESC
        LIMIT 10
        """
    )
    catalog = await conn.fetch(
        """
        SELECT crop_id, table_name, version, status
        FROM dws.standard_catalog
        ORDER BY crop_id
        """
    )
    taxonomy_stats = await conn.fetchrow(
        """
        SELECT
            (SELECT COUNT(*) FROM ods.kg_node WHERE node_type = 'use') AS uses,
            (SELECT COUNT(*) FROM ods.kg_node WHERE node_type = 'mgmt_stage') AS mgmt_stages,
            (SELECT COUNT(*) FROM ods.kg_node WHERE node_type = 'moisture_stage') AS moisture_stages,
            (SELECT COUNT(*) FROM ods.mgmt_task) AS tasks
        """
    )
    return {
        "graph_views": [dict(r) for r in graph_views],
        "crops": [dict(r) for r in crops],
        "plots": [dict(r) for r in plots],
        "catalog": [dict(r) for r in catalog],
        "recent_decisions": [dict(r) for r in recent],
        "taxonomy_stats": dict(taxonomy_stats) if taxonomy_stats else {},
    }
