#!/usr/bin/env python3
# Purpose: upsert Prompt Library markdown + meta.json into Postgres plib.*
# Module: apps.prompt-library.db
# Public: seed_from_content.main (compose plib-schema)

from __future__ import annotations

import hashlib
import json
import os
import re
import sys
from pathlib import Path

import psycopg

CONTENT_ROOT = Path(os.environ.get("PLIB_CONTENT_DIR", "/content"))
COLLECTION_META = {
    "agri_aiot": {
        "title": "农业 AIoT 设备研判",
        "summary": "五类设备填空框：骨架写死，模型只填槽位。对齐 saas_ai_device_remarks。",
        "sort_ord": 10,
        "meta": {"align": "saas_ai_device_remarks", "principle": "fill_frame"},
    }
}


def sha256_text(text: str) -> str:
    return hashlib.sha256(text.encode("utf-8")).hexdigest()


def extract_fenced_after_heading(md: str, heading_prefix: str) -> str | None:
    """Return first ``` fence body after a ## heading that startswith prefix."""
    pattern = rf"(?ms)^##\s+{re.escape(heading_prefix)}[^\n]*\n+```(?:\w*)?\n(.*?)```"
    m = re.search(pattern, md)
    return m.group(1).strip() if m else None


def extract_all_user_blocks(md: str) -> dict[str, str]:
    """Map user-variant labels to fenced bodies (VL / 文本兜底 / 有截图 / …)."""
    out: dict[str, str] = {}
    for m in re.finditer(
        r"(?ms)^##\s+User([^\n]*)\n+```(?:\w*)?\n(.*?)```",
        md,
    ):
        label = (m.group(1) or "").strip(" ·").strip()
        key = "user_primary"
        # Order matters: 文本兜底 headings may contain the letters "VL".
        if "文本" in label or "兜底" in label:
            key = "user_text_fallback"
        elif "无截图" in label:
            key = "user_empty"
        elif label.startswith("VL") or "代表图" in label:
            key = "user_vl"
        elif "有截图" in label:
            key = "user_image"
        elif "24h" in label and "无" in label:
            key = "user_empty"
        elif label:
            key = "user_" + re.sub(r"\W+", "_", label).strip("_").lower()
        out[key] = m.group(2).strip()
    if "user_primary" not in out and "user_vl" not in out and "user_image" not in out:
        primary = extract_fenced_after_heading(md, "User")
        if primary:
            out["user_primary"] = primary
    return out


def extract_slot_map(md: str) -> list[dict[str, str]]:
    rows: list[dict[str, str]] = []
    in_table = False
    for line in md.splitlines():
        if line.strip().startswith("| 槽位"):
            in_table = True
            continue
        if in_table:
            if not line.strip().startswith("|"):
                break
            if re.match(r"^\|\s*-+", line):
                continue
            cols = [c.strip() for c in line.strip().strip("|").split("|")]
            if len(cols) >= 2:
                rows.append({"slot": cols[0], "source": cols[1]})
    return rows


def extract_variables(text: str) -> list[str]:
    found = sorted(set(re.findall(r"\{\{(\w+)\}\}", text)))
    return found


def parse_prompt_md(md: str) -> dict:
    title_m = re.search(r"(?m)^#\s+(.+)$", md)
    title = title_m.group(1).strip() if title_m else "untitled"
    system_text = extract_fenced_after_heading(md, "System") or ""
    user_blocks = extract_all_user_blocks(md)
    # Capture empty-telemetry skeletons nested inside fences as separate if marked
    parts = {
        **user_blocks,
        "slot_map": extract_slot_map(md),
        "variables": extract_variables(md),
    }
    # Taxonomy section (plain bullets, not fence)
    tax = re.search(
        r"(?m)^##\s+形态参考[^\n]*\n(.*?)(?=\n##\s|\Z)",
        md,
        flags=re.S,
    )
    if tax:
        parts["taxonomy_ref"] = tax.group(1).strip()
    return {
        "title": title,
        "system_text": system_text,
        "principle": "fill_frame: skeleton fixed; model fills slots only",
        "parts": parts,
        "body_md": md,
    }


def upsert_tree(conn: psycopg.Connection, root: Path) -> int:
    if not root.is_dir():
        raise SystemExit(f"content root missing: {root}")

    count = 0
    for coll_dir in sorted(p for p in root.iterdir() if p.is_dir()):
        coll_id = coll_dir.name
        cm = COLLECTION_META.get(
            coll_id,
            {
                "title": coll_id,
                "summary": "",
                "sort_ord": 100,
                "meta": {},
            },
        )
        with conn.cursor() as cur:
            cur.execute(
                """
                INSERT INTO plib.collection (id, title, summary, sort_ord, meta)
                VALUES (%s, %s, %s, %s, %s::jsonb)
                ON CONFLICT (id) DO UPDATE SET
                    title = EXCLUDED.title,
                    summary = EXCLUDED.summary,
                    sort_ord = EXCLUDED.sort_ord,
                    meta = EXCLUDED.meta,
                    updated_at = now()
                """,
                (
                    coll_id,
                    cm["title"],
                    cm["summary"],
                    cm["sort_ord"],
                    json.dumps(cm["meta"], ensure_ascii=False),
                ),
            )

        for cat_dir in sorted(p for p in coll_dir.iterdir() if p.is_dir()):
            meta_path = cat_dir / "meta.json"
            md_path = cat_dir / "fill_frame.md"
            if not meta_path.is_file() or not md_path.is_file():
                print(f"  skip {cat_dir}: need meta.json + fill_frame.md")
                continue
            meta = json.loads(meta_path.read_text(encoding="utf-8"))
            md = md_path.read_text(encoding="utf-8")
            parsed = parse_prompt_md(md)
            cat_id = f"{coll_id}.{meta['code']}"
            source_path = str(cat_dir.relative_to(root))
            prompt_id = f"{cat_id}.{meta['slug']}.v1"
            digest = sha256_text(md + json.dumps(meta, sort_keys=True, ensure_ascii=False))

            with conn.cursor() as cur:
                cur.execute(
                    """
                    INSERT INTO plib.category (
                        id, collection_id, code, title, title_full,
                        device_type, window_label, batch_label,
                        sort_ord, source_path, meta
                    ) VALUES (
                        %s, %s, %s, %s, %s,
                        %s, %s, %s,
                        %s, %s, %s::jsonb
                    )
                    ON CONFLICT (id) DO UPDATE SET
                        title = EXCLUDED.title,
                        title_full = EXCLUDED.title_full,
                        device_type = EXCLUDED.device_type,
                        window_label = EXCLUDED.window_label,
                        batch_label = EXCLUDED.batch_label,
                        sort_ord = EXCLUDED.sort_ord,
                        source_path = EXCLUDED.source_path,
                        meta = EXCLUDED.meta,
                        updated_at = now()
                    """,
                    (
                        cat_id,
                        coll_id,
                        meta["code"],
                        meta["title"],
                        meta.get("title_full") or meta["title"],
                        meta.get("device_type"),
                        meta.get("window_label") or "",
                        meta.get("batch_label") or "",
                        int(meta.get("sort_ord") or 0),
                        source_path,
                        json.dumps(meta, ensure_ascii=False),
                    ),
                )
                cur.execute(
                    """
                    INSERT INTO plib.prompt (
                        id, category_id, slug, title, status, version,
                        principle, system_text, body_md, parts, tags,
                        source_path, content_sha256
                    ) VALUES (
                        %s, %s, %s, %s, 'active', 1,
                        %s, %s, %s, %s::jsonb, %s,
                        %s, %s
                    )
                    ON CONFLICT (id) DO UPDATE SET
                        title = EXCLUDED.title,
                        principle = EXCLUDED.principle,
                        system_text = EXCLUDED.system_text,
                        body_md = EXCLUDED.body_md,
                        parts = EXCLUDED.parts,
                        tags = EXCLUDED.tags,
                        source_path = EXCLUDED.source_path,
                        content_sha256 = EXCLUDED.content_sha256,
                        updated_at = now()
                    """,
                    (
                        prompt_id,
                        cat_id,
                        meta["slug"],
                        parsed["title"],
                        parsed["principle"],
                        parsed["system_text"],
                        parsed["body_md"],
                        json.dumps(parsed["parts"], ensure_ascii=False),
                        list(meta.get("tags") or []),
                        f"{source_path}/fill_frame.md",
                        digest,
                    ),
                )
            count += 1
            print(f"  upsert {prompt_id}")
    return count


def main() -> None:
    host = os.environ.get("POSTGRES_HOST") or os.environ.get("PGHOST") or "db"
    port = os.environ.get("POSTGRES_PORT") or os.environ.get("PGPORT") or "5432"
    user = os.environ.get("POSTGRES_USER") or os.environ.get("PGUSER")
    password = os.environ.get("POSTGRES_PASSWORD") or os.environ.get("PGPASSWORD")
    dbname = os.environ.get("POSTGRES_DB") or os.environ.get("PGDATABASE")
    if not user or not password or not dbname:
        raise SystemExit("POSTGRES_USER/PASSWORD/DB (or PG*) required")

    print(f"plib content sync ← {CONTENT_ROOT}")
    with psycopg.connect(
        host=host,
        port=port,
        user=user,
        password=password,
        dbname=dbname,
    ) as conn:
        n = upsert_tree(conn, CONTENT_ROOT)
        conn.commit()
    print(f"plib content sync done prompts={n}")


if __name__ == "__main__":
    try:
        main()
    except Exception as exc:  # noqa: BLE001 — entrypoint should surface failures
        print(f"seed_from_content failed: {exc}", file=sys.stderr)
        raise
