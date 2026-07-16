# Purpose: catalog + search routes for Prompt Library (plib schema).
# Module: apps.prompt-library.api
# Public: router

from __future__ import annotations

import json
from typing import Any

from fastapi import APIRouter, HTTPException, Query
from psycopg.rows import dict_row

from db import get_pool

router = APIRouter(prefix="/v1", tags=["prompt-library"])


def _parse_jsonb(value: Any) -> Any:
    if isinstance(value, str):
        return json.loads(value)
    return value


@router.get("/catalog")
async def catalog() -> dict[str, Any]:
    """Tree: collections → categories → prompt summaries."""
    pool = await get_pool()
    async with pool.connection() as conn:
        async with conn.cursor(row_factory=dict_row) as cur:
            await cur.execute(
                """
                SELECT id, title, summary, sort_ord, meta
                FROM plib.collection
                ORDER BY sort_ord, id
                """
            )
            collections = await cur.fetchall()
            await cur.execute(
                """
                SELECT
                    c.id, c.collection_id, c.code, c.title, c.title_full,
                    c.device_type, c.window_label, c.batch_label, c.sort_ord,
                    c.source_path,
                    p.id AS prompt_id, p.slug, p.title AS prompt_title,
                    p.tags, p.version, p.content_sha256
                FROM plib.category c
                LEFT JOIN plib.prompt p
                  ON p.category_id = c.id AND p.status = 'active'
                ORDER BY c.collection_id, c.sort_ord, c.code
                """
            )
            categories = await cur.fetchall()

    by_coll: dict[str, list[dict[str, Any]]] = {c["id"]: [] for c in collections}
    for row in categories:
        cid = row["collection_id"]
        if cid not in by_coll:
            by_coll[cid] = []
        by_coll[cid].append(
            {
                "id": row["id"],
                "code": row["code"],
                "title": row["title"],
                "title_full": row["title_full"],
                "device_type": row["device_type"],
                "window_label": row["window_label"],
                "batch_label": row["batch_label"],
                "sort_ord": row["sort_ord"],
                "source_path": row["source_path"],
                "prompt": None
                if not row["prompt_id"]
                else {
                    "id": row["prompt_id"],
                    "slug": row["slug"],
                    "title": row["prompt_title"],
                    "tags": row["tags"] or [],
                    "version": row["version"],
                    "content_sha256": row["content_sha256"],
                },
            }
        )

    return {
        "collections": [
            {
                "id": c["id"],
                "title": c["title"],
                "summary": c["summary"],
                "sort_ord": c["sort_ord"],
                "meta": _parse_jsonb(c["meta"]),
                "categories": by_coll.get(c["id"], []),
            }
            for c in collections
        ]
    }


@router.get("/prompts/{prompt_id}")
async def get_prompt(prompt_id: str) -> dict[str, Any]:
    pool = await get_pool()
    async with pool.connection() as conn:
        async with conn.cursor(row_factory=dict_row) as cur:
            await cur.execute(
                """
                SELECT
                    p.id, p.slug, p.title, p.status, p.version,
                    p.principle, p.system_text, p.body_md, p.parts, p.tags,
                    p.source_path, p.content_sha256, p.updated_at,
                    c.id AS category_id, c.code AS category_code,
                    c.title AS category_title, c.device_type,
                    c.window_label, c.batch_label,
                    col.id AS collection_id, col.title AS collection_title
                FROM plib.prompt p
                JOIN plib.category c ON c.id = p.category_id
                JOIN plib.collection col ON col.id = c.collection_id
                WHERE p.id = %s
                """,
                (prompt_id,),
            )
            row = await cur.fetchone()
    if not row:
        raise HTTPException(status_code=404, detail="prompt not found")
    return {
        "id": row["id"],
        "slug": row["slug"],
        "title": row["title"],
        "status": row["status"],
        "version": row["version"],
        "principle": row["principle"],
        "system_text": row["system_text"],
        "body_md": row["body_md"],
        "parts": _parse_jsonb(row["parts"]),
        "tags": row["tags"] or [],
        "source_path": row["source_path"],
        "content_sha256": row["content_sha256"],
        "updated_at": row["updated_at"].isoformat() if row["updated_at"] else None,
        "category": {
            "id": row["category_id"],
            "code": row["category_code"],
            "title": row["category_title"],
            "device_type": row["device_type"],
            "window_label": row["window_label"],
            "batch_label": row["batch_label"],
        },
        "collection": {
            "id": row["collection_id"],
            "title": row["collection_title"],
        },
    }


@router.get("/by-device/{device_type}")
async def by_device(device_type: str) -> dict[str, Any]:
    pool = await get_pool()
    async with pool.connection() as conn:
        async with conn.cursor(row_factory=dict_row) as cur:
            await cur.execute(
                """
                SELECT p.id
                FROM plib.category c
                JOIN plib.prompt p ON p.category_id = c.id AND p.status = 'active'
                WHERE c.device_type = %s
                ORDER BY p.version DESC
                LIMIT 1
                """,
                (device_type,),
            )
            row = await cur.fetchone()
    if not row:
        raise HTTPException(status_code=404, detail="device_type not found")
    return await get_prompt(row["id"])


@router.get("/search")
async def search(q: str = Query(min_length=1, max_length=200)) -> dict[str, Any]:
    pool = await get_pool()
    async with pool.connection() as conn:
        async with conn.cursor(row_factory=dict_row) as cur:
            await cur.execute(
                """
                SELECT
                    p.id, p.slug, p.title, p.tags,
                    c.device_type, c.title AS category_title,
                    ts_rank(p.search, plainto_tsquery('simple', %s)) AS rank
                FROM plib.prompt p
                JOIN plib.category c ON c.id = p.category_id
                WHERE p.status = 'active'
                  AND p.search @@ plainto_tsquery('simple', %s)
                ORDER BY rank DESC
                LIMIT 40
                """,
                (q, q),
            )
            rows = await cur.fetchall()
    return {
        "q": q,
        "hits": [
            {
                "id": r["id"],
                "slug": r["slug"],
                "title": r["title"],
                "tags": r["tags"] or [],
                "device_type": r["device_type"],
                "category_title": r["category_title"],
                "rank": float(r["rank"] or 0),
            }
            for r in rows
        ],
    }
