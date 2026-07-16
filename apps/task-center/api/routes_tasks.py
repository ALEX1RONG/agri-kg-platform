# Purpose: Task Center routes against layered tc.* TMS schema.
# Module: apps.task-center.api
# Public: router

from __future__ import annotations

import json
from typing import Any

from fastapi import APIRouter, HTTPException, Query
from psycopg.rows import dict_row

from db import get_pool

router = APIRouter(prefix="/v1", tags=["task-center"])


def _jsonb(value: Any) -> Any:
    if isinstance(value, str):
        return json.loads(value)
    return value


def _iso(value: Any) -> str | None:
    return value.isoformat() if value else None


def _task_row(r: dict[str, Any]) -> dict[str, Any]:
    """Map DB row → API task DTO (keeps prior field names for the web client)."""
    return {
        "id": r["id"],
        "title": r["title"],
        "kind": r["kind_id"],
        "kind_label": r.get("kind_title") or r["kind_id"],
        "task_category": r["nature_id"],
        "task_category_label": r.get("nature_title") or r["nature_id"],
        "task_category_blurb": r.get("nature_blurb") or "",
        "trigger_source": r.get("trigger_source_id"),
        "trigger_source_label": r.get("trigger_title"),
        "status": r["status"],
        "area_name": r["area_name"],
        "plot_code": r.get("plot_code"),
        "plot_title": r.get("plot_title") or r["area_name"],
        "village_id": r.get("village_id"),
        "village_code": r.get("village_code"),
        "village_title": r.get("village_title"),
        "subject": r["subject"],
        "priority": r["priority"],
        "summary": r["summary"],
        "assignee_label": r.get("assignee_label") or "",
        "planned_at": _iso(r.get("planned_at")),
        "due_at": _iso(r.get("due_at")),
        "project_id": r.get("project_id"),
        "project_code": r.get("project_code"),
        "project_title": r.get("project_title"),
        "template_title": r["template_title"],
        "template_code": r.get("template_code"),
        "nodes_done": int(r["nodes_done"] or 0),
        "nodes_total": int(r["nodes_total"] or 0),
        "created_at": _iso(r.get("created_at")),
        "updated_at": _iso(r.get("updated_at")),
    }


TASK_SELECT = """
    SELECT
        t.id, t.title, t.status, t.priority, t.summary,
        t.area_name, t.subject, t.assignee_label,
        t.nature_id, t.kind_id, t.trigger_source_id, t.template_id,
        t.project_id, t.village_id, t.plot_id,
        t.planned_at, t.due_at, t.created_at, t.updated_at,
        n.title AS nature_title, n.blurb AS nature_blurb,
        k.title AS kind_title,
        trg.title AS trigger_title,
        p.code AS project_code, p.title AS project_title,
        v.code AS village_code, v.title AS village_title,
        pl.code AS plot_code, pl.title AS plot_title,
        wt.title AS template_title, wt.code AS template_code,
        (
          SELECT count(*) FROM tc.workflow_step s
          JOIN tc.workflow_run r ON r.id = s.run_id
          WHERE r.task_id = t.id AND s.status IN ('ok', 'fail', 'skip')
        ) AS nodes_done,
        (
          SELECT count(*) FROM tc.workflow_step s
          JOIN tc.workflow_run r ON r.id = s.run_id
          WHERE r.task_id = t.id
        ) AS nodes_total
    FROM tc.task t
    JOIN tc.task_nature n ON n.id = t.nature_id
    JOIN tc.workflow_kind k ON k.id = t.kind_id
    JOIN tc.trigger_source trg ON trg.id = t.trigger_source_id
    JOIN tc.project p ON p.id = t.project_id
    LEFT JOIN tc.village v ON v.id = t.village_id
    LEFT JOIN tc.plot pl ON pl.id = t.plot_id
    JOIN tc.workflow_template wt ON wt.id = t.template_id
"""


@router.get("/kinds")
async def kinds() -> dict[str, Any]:
    pool = await get_pool()
    async with pool.connection() as conn:
        async with conn.cursor(row_factory=dict_row) as cur:
            await cur.execute(
                "SELECT id, title, blurb, sort_ord FROM tc.workflow_kind ORDER BY sort_ord"
            )
            rows = await cur.fetchall()
    return {"kinds": [{"id": r["id"], "title": r["title"], "blurb": r["blurb"]} for r in rows]}


@router.get("/categories")
async def categories() -> dict[str, Any]:
    pool = await get_pool()
    async with pool.connection() as conn:
        async with conn.cursor(row_factory=dict_row) as cur:
            await cur.execute(
                "SELECT id, title, blurb, sort_ord FROM tc.task_nature ORDER BY sort_ord"
            )
            rows = await cur.fetchall()
    return {
        "categories": [
            {
                "id": r["id"],
                "title": r["title"],
                "blurb": r["blurb"],
                "sort_ord": r["sort_ord"],
            }
            for r in rows
        ]
    }


@router.get("/projects")
async def list_projects() -> dict[str, Any]:
    pool = await get_pool()
    async with pool.connection() as conn:
        async with conn.cursor(row_factory=dict_row) as cur:
            await cur.execute(
                """
                SELECT
                    p.id, p.code, p.title, p.summary, p.region, p.sort_ord,
                    (SELECT count(*) FROM tc.task t WHERE t.project_id = p.id) AS task_count,
                    (
                      SELECT count(*) FROM tc.task t
                      WHERE t.project_id = p.id AND t.status = 'running'
                    ) AS running_count
                FROM tc.project p
                WHERE p.status = 'active'
                ORDER BY p.sort_ord, p.title
                """
            )
            rows = await cur.fetchall()
    return {
        "projects": [
            {
                "id": r["id"],
                "code": r["code"],
                "title": r["title"],
                "summary": r["summary"],
                "region": r["region"],
                "task_count": int(r["task_count"] or 0),
                "running_count": int(r["running_count"] or 0),
            }
            for r in rows
        ]
    }


@router.get("/projects/{project_code}")
async def get_project(project_code: str) -> dict[str, Any]:
    pool = await get_pool()
    async with pool.connection() as conn:
        async with conn.cursor(row_factory=dict_row) as cur:
            await cur.execute(
                """
                SELECT id, code, title, summary, region
                FROM tc.project
                WHERE code = %s AND status = 'active'
                """,
                (project_code,),
            )
            proj = await cur.fetchone()
            if not proj:
                raise HTTPException(status_code=404, detail="project not found")

            await cur.execute(
                """
                SELECT
                    v.id, v.code, v.title, v.summary, v.sort_ord,
                    count(t.id) AS task_count,
                    count(t.id) FILTER (WHERE t.status = 'running') AS running_count,
                    (
                      SELECT count(*) FROM tc.plot pl WHERE pl.village_id = v.id
                    ) AS plot_count
                FROM tc.village v
                LEFT JOIN tc.task t ON t.village_id = v.id
                WHERE v.project_id = %s
                GROUP BY v.id, v.code, v.title, v.summary, v.sort_ord
                ORDER BY v.sort_ord, v.title
                """,
                (proj["id"],),
            )
            villages = await cur.fetchall()

    return {
        "id": proj["id"],
        "code": proj["code"],
        "title": proj["title"],
        "summary": proj["summary"],
        "region": proj["region"],
        "villages": [
            {
                "id": v["id"],
                "code": v["code"],
                "title": v["title"],
                "summary": v["summary"],
                "sort_ord": v["sort_ord"],
                "task_count": int(v["task_count"] or 0),
                "running_count": int(v["running_count"] or 0),
                "plot_count": int(v["plot_count"] or 0),
            }
            for v in villages
        ],
    }


@router.get("/projects/{project_code}/villages/{village_code}")
async def get_village(project_code: str, village_code: str) -> dict[str, Any]:
    pool = await get_pool()
    async with pool.connection() as conn:
        async with conn.cursor(row_factory=dict_row) as cur:
            await cur.execute(
                """
                SELECT
                    v.id, v.code, v.title, v.summary,
                    p.id AS project_id, p.code AS project_code, p.title AS project_title
                FROM tc.village v
                JOIN tc.project p ON p.id = v.project_id
                WHERE p.code = %s AND v.code = %s AND p.status = 'active'
                """,
                (project_code, village_code),
            )
            vil = await cur.fetchone()
            if not vil:
                raise HTTPException(status_code=404, detail="village not found")

            await cur.execute(
                """
                SELECT
                    n.id, n.title, n.blurb, n.sort_ord,
                    count(t.id) AS task_count,
                    count(t.id) FILTER (WHERE t.status = 'running') AS running_count
                FROM tc.task_nature n
                LEFT JOIN tc.task t
                  ON t.nature_id = n.id AND t.village_id = %s
                GROUP BY n.id, n.title, n.blurb, n.sort_ord
                ORDER BY n.sort_ord
                """,
                (vil["id"],),
            )
            cats = await cur.fetchall()

    return {
        "id": vil["id"],
        "code": vil["code"],
        "title": vil["title"],
        "summary": vil["summary"],
        "project_id": vil["project_id"],
        "project_code": vil["project_code"],
        "project_title": vil["project_title"],
        "categories": [
            {
                "id": c["id"],
                "title": c["title"],
                "blurb": c["blurb"],
                "sort_ord": c["sort_ord"],
                "task_count": int(c["task_count"] or 0),
                "running_count": int(c["running_count"] or 0),
            }
            for c in cats
        ],
    }


@router.get("/tasks")
async def list_tasks(
    project: str | None = Query(default=None, description="project code"),
    village: str | None = Query(default=None, description="village code"),
    category: str | None = Query(default=None, description="task nature id"),
    kind: str | None = Query(default=None),
    status: str | None = Query(default=None),
) -> dict[str, Any]:
    clauses: list[str] = []
    params: list[Any] = []
    if project:
        clauses.append("p.code = %s")
        params.append(project)
    if village:
        clauses.append("v.code = %s")
        params.append(village)
    if category:
        clauses.append("t.nature_id = %s")
        params.append(category)
    if kind:
        clauses.append("t.kind_id = %s")
        params.append(kind)
    if status:
        clauses.append("t.status = %s")
        params.append(status)
    where = f"WHERE {' AND '.join(clauses)}" if clauses else ""

    pool = await get_pool()
    async with pool.connection() as conn:
        async with conn.cursor(row_factory=dict_row) as cur:
            await cur.execute(
                f"""
                {TASK_SELECT}
                {where}
                ORDER BY t.created_at DESC
                LIMIT 100
                """,
                params,
            )
            rows = await cur.fetchall()

    return {"tasks": [_task_row(r) for r in rows]}


@router.get("/tasks/{task_id}")
async def get_task(task_id: str) -> dict[str, Any]:
    pool = await get_pool()
    async with pool.connection() as conn:
        async with conn.cursor(row_factory=dict_row) as cur:
            await cur.execute(
                f"""
                {TASK_SELECT}
                WHERE t.id = %s
                """,
                (task_id,),
            )
            task = await cur.fetchone()
            if not task:
                raise HTTPException(status_code=404, detail="task not found")

            await cur.execute(
                """
                SELECT id, template_id, status, started_at, finished_at
                FROM tc.workflow_run
                WHERE task_id = %s
                """,
                (task_id,),
            )
            run = await cur.fetchone()
            if not run:
                raise HTTPException(status_code=404, detail="workflow run not found")

            await cur.execute(
                """
                SELECT
                    node_key, title, node_type, node_type_title, node_type_short,
                    node_type_blurb, sort_ord, status, status_title, status_blurb,
                    status_color, summary, output, config, started_at, finished_at
                FROM tc.v_workflow_step_detail
                WHERE run_id = %s
                ORDER BY sort_ord, node_key
                """,
                (run["id"],),
            )
            steps = await cur.fetchall()

            await cur.execute(
                """
                SELECT from_key, to_key, label
                FROM tc.workflow_edge_def
                WHERE template_id = %s
                """,
                (run["template_id"],),
            )
            edges = await cur.fetchall()

            await cur.execute(
                "SELECT summary FROM tc.workflow_template WHERE id = %s",
                (task["template_id"],),
            )
            tpl = await cur.fetchone()

            await cur.execute(
                """
                SELECT event_type, from_status, to_status, message,
                       actor_label, created_at
                FROM tc.task_event
                WHERE task_id = %s
                ORDER BY created_at ASC
                LIMIT 50
                """,
                (task_id,),
            )
            events = await cur.fetchall()

    payload = _task_row(task)
    payload["template_summary"] = tpl["summary"] if tpl else ""
    payload["run"] = {
        "id": run["id"],
        "status": run["status"],
        "started_at": _iso(run["started_at"]),
        "finished_at": _iso(run["finished_at"]),
    }
    payload["events"] = [
        {
            "event_type": e["event_type"],
            "from_status": e["from_status"],
            "to_status": e["to_status"],
            "message": e["message"],
            "actor_label": e["actor_label"],
            "created_at": _iso(e["created_at"]),
        }
        for e in events
    ]
    payload["graph"] = {
        "nodes": [
            {
                "id": s["node_key"],
                "label": s["title"],
                "node_type": s["node_type"],
                "node_type_title": s["node_type_title"],
                "node_type_short": s["node_type_short"],
                "node_type_blurb": s["node_type_blurb"],
                "sort_ord": s["sort_ord"],
                "status": s["status"],
                "status_title": s["status_title"],
                "status_blurb": s["status_blurb"],
                "status_color": s["status_color"],
                "summary": s["summary"],
                "output": _jsonb(s["output"]),
                "config": _jsonb(s["config"]),
                "started_at": _iso(s["started_at"]),
                "finished_at": _iso(s["finished_at"]),
            }
            for s in steps
        ],
        "edges": [
            {
                "id": f"{e['from_key']}->{e['to_key']}",
                "from": e["from_key"],
                "to": e["to_key"],
                "label": e["label"] or "",
            }
            for e in edges
        ],
    }
    return payload
