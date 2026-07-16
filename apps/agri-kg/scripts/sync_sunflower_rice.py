#!/usr/bin/env python3
# Purpose: parse Desktop 种子/向日葵+水稻 → corn-parity KG seed (S006).
# Module: apps.agri_kg.scripts
# Public: scripts/sync_sunflower_rice.py
#
# Mirrors corn shape: crop → use → mgmt_stage (+ phenology meta) → tasks.
# Moisture/STD layer is omitted until vault gains 墒情/ docs (corn-only today).

from __future__ import annotations

import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DOCS = Path("/Users/alex/Desktop/种子")
OUT = ROOT / "db/seed/S006__sunflower_rice_kg.sql"

STAGE_RE = re.compile(r"^(S\d+)")


def sql_str(value: str | None) -> str:
    if value is None or value == "":
        return "NULL"
    return "'" + value.replace("'", "''") + "'"


def sql_json(obj: dict) -> str:
    return "'" + json.dumps(obj, ensure_ascii=False).replace("'", "''") + "'::jsonb"


def parse_table_fields(block: str) -> dict[str, str]:
    fields: dict[str, str] = {}
    for line in block.splitlines():
        if not line.strip().startswith("|") or "---" in line:
            continue
        cells = [c.strip() for c in line.strip().strip("|").split("|")]
        if len(cells) < 2:
            continue
        key = cells[0].strip("*").strip()
        val = cells[1].replace("<br>", "\n").strip()
        if key and key not in {"字段", "Field"}:
            fields[key] = val
    return fields


def compose_execution_std(fields: dict[str, str]) -> str | None:
    """Pack corn-style secondary fields so match UI / graph titles stay rich."""
    parts: list[str] = []
    primary = fields.get("作业执行标准")
    if primary:
        parts.append(primary)
    for label, key in (
        ("管理要点", "管理要点"),
        ("最适土壤墒情", "最适土壤墒情"),
        ("潜在风险", "潜在风险"),
        ("验收标准", "验收标准"),
        ("预警提示", "预警提示"),
        ("备注", "备注"),
    ):
        val = fields.get(key)
        if val and val not in (primary or ""):
            parts.append(f"【{label}】{val}")
    return "\n".join(parts) if parts else None


def parse_stage_tasks(path: Path, use_code: str) -> list[dict[str, str]]:
    stage_match = STAGE_RE.match(path.name.split("-", 1)[0])
    if not stage_match:
        return []
    stage_code = stage_match.group(1)
    text = path.read_text(encoding="utf-8")
    chunks = re.split(r"\n### ", text)
    tasks: list[dict[str, str]] = []
    for chunk in chunks[1:]:
        lines = chunk.splitlines()
        task_name = lines[0].strip()
        if not task_name or task_name.startswith("#"):
            continue
        fields = parse_table_fields(chunk)
        name = fields.get("防御性任务") or task_name
        tasks.append(
            {
                "use_code": use_code,
                "stage_code": stage_code,
                "task_name": name,
                "time_window": fields.get("时间窗口") or fields.get("关键物候"),
                "execution_std": compose_execution_std(fields) or "",
                "defense_purpose": fields.get("防御目的") or "",
            }
        )
    return tasks


def parse_overview_traits(path: Path, purpose: str) -> dict:
    text = path.read_text(encoding="utf-8")
    traits: dict[str, str] = {"purpose": purpose}
    for line in text.splitlines():
        if not line.startswith("|"):
            continue
        cells = [c.strip() for c in line.strip().strip("|").split("|")]
        if len(cells) < 2:
            continue
        key, val = cells[0], cells[1]
        if key in {"密度", "栽插密度"}:
            traits["density"] = val
        elif key == "全生育期":
            traits["maturity"] = val
        elif key == "收获":
            traits["harvest"] = val
        elif key == "氮肥定额参考":
            traits["n_rate"] = val
        elif key == "育秧":
            traits["seedling"] = val
    return traits


def parse_phenology(path: Path) -> dict[str, dict[str, str]]:
    """Map S* → {phenology, gdd?} from 20-生育期说明.md tables."""
    if not path.exists():
        return {}
    out: dict[str, dict[str, str]] = {}
    for line in path.read_text(encoding="utf-8").splitlines():
        if not line.strip().startswith("|") or "---" in line:
            continue
        cells = [c.strip() for c in line.strip().strip("|").split("|")]
        if len(cells) < 2:
            continue
        code_idx = next((i for i, c in enumerate(cells) if STAGE_RE.match(c)), None)
        if code_idx is None:
            continue
        code = cells[code_idx]
        if code in {"编码", "阶段"}:
            continue
        meta: dict[str, str] = {}
        # Columns after the stage code: phenology / 积温 (skip 序号-only cells)
        for c in cells[code_idx + 1 :]:
            if not c or c == "—" or "序号" in c:
                continue
            if "℃" in c or "积温" in c:
                meta["gdd"] = c
            else:
                meta["phenology"] = c
        # Fallback: stage name column before code
        if "phenology" not in meta and code_idx > 0 and cells[0] not in {"阶段", "编码"}:
            meta["phenology"] = cells[0]
        if meta:
            out[code] = meta
    return out


def emit_tasks(lines: list[str], tasks: list[dict[str, str]]) -> None:
    counters: dict[tuple[str, str], int] = {}
    for t in tasks:
        key = (t["use_code"], t["stage_code"])
        counters[key] = counters.get(key, 0) + 1
        sort_order = counters[key]
        task_id = f"TASK_{t['use_code']}_{t['stage_code']}_{sort_order:02d}"
        lines.append(
            "INSERT INTO ods.mgmt_task "
            "(task_id, use_code, stage_code, task_name, time_window, execution_std, defense_purpose, sort_order) VALUES ("
            f"{sql_str(task_id)}, {sql_str(t['use_code'])}, {sql_str(t['stage_code'])}, "
            f"{sql_str(t['task_name'])}, {sql_str(t['time_window'])}, "
            f"{sql_str(t['execution_std'] or None)}, {sql_str(t['defense_purpose'] or None)}, {sort_order}"
            ") ON CONFLICT (task_id) DO UPDATE SET "
            "task_name = EXCLUDED.task_name, time_window = EXCLUDED.time_window, "
            "execution_std = EXCLUDED.execution_std, defense_purpose = EXCLUDED.defense_purpose, "
            "sort_order = EXCLUDED.sort_order;"
        )


def emit_mgmt_nodes(
    lines: list[str],
    *,
    prefix: str,
    parent_expr: str,
    folder_prefix: str,
    stages: list[tuple[str, str, str, int]],
    phenology: dict[str, dict[str, str]],
    use_pairs: list[tuple[str, str]] | None,
) -> None:
    """Emit one INSERT per (use, stage) so meta can carry phenology like corn monitor_stage."""
    rows: list[str] = []
    if use_pairs:
        for use_code, folder in use_pairs:
            for code, name, file, ord_ in stages:
                node_id = f"{prefix}_{use_code}_{code}"
                parent = f"{prefix}_{use_code}"
                meta = {"phenology": phenology.get(code, {}).get("phenology", name)}
                if phenology.get(code, {}).get("gdd"):
                    meta["gdd"] = phenology[code]["gdd"]
                meta["monitor_stage"] = meta["phenology"]
                path = f"{folder_prefix}/{folder}/{file}"
                rows.append(
                    f"({sql_str(node_id)}, {sql_str(parent)}, 'mgmt_stage', {sql_str(code)}, "
                    f"{sql_str(name)}, {sql_str(path)}, {ord_}, {sql_json(meta)})"
                )
    else:
        for code, name, file, ord_ in stages:
            node_id = f"{prefix}_{code}"
            meta = {"phenology": phenology.get(code, {}).get("phenology", name)}
            if phenology.get(code, {}).get("gdd"):
                meta["gdd"] = phenology[code]["gdd"]
            meta["monitor_stage"] = meta["phenology"]
            path = f"{folder_prefix}/{file}"
            rows.append(
                f"({sql_str(node_id)}, {sql_str(parent_expr)}, 'mgmt_stage', {sql_str(code)}, "
                f"{sql_str(name)}, {sql_str(path)}, {ord_}, {sql_json(meta)})"
            )
    lines.append(
        "INSERT INTO ods.kg_node "
        "(node_id, parent_id, node_type, node_code, node_name, folder_path, sort_order, meta) VALUES"
    )
    lines.append(",\n".join(rows) + ";")
    lines.append("")


def emit_stage_rules(
    lines: list[str],
    *,
    crop_id_expr: str,
    use_code: str,
    rule_prefix: str,
    stages: list[tuple[str, str, str, int]],
    phenology: dict[str, dict[str, str]],
) -> None:
    rows: list[str] = []
    for code, name, _file, ord_ in stages:
        notes = {"phenology": phenology.get(code, {}).get("phenology", name), "ord": ord_}
        if phenology.get(code, {}).get("gdd"):
            notes["gdd"] = phenology[code]["gdd"]
        # Day windows unknown in vault — keep ordinal placeholders; phenology in risk_notes
        rows.append(
            f"({sql_str(rule_prefix + code)}, {sql_str(crop_id_expr)}, {sql_str(code)}, "
            f"{sql_str(name)}, 'mgmt', {sql_str(use_code)}, {ord_}, {ord_}, {sql_json(notes)})"
        )
    lines.append(
        "INSERT INTO ods.crop_stage_rules "
        "(rule_id, crop_id, stage_code, stage_name, stage_kind, use_code, "
        "day_window_start, day_window_end, risk_notes) VALUES"
    )
    lines.append(",\n".join(rows))
    lines.append(
        "ON CONFLICT (rule_id) DO UPDATE SET "
        "stage_name = EXCLUDED.stage_name, risk_notes = EXCLUDED.risk_notes;"
    )
    lines.append("")


def main() -> int:
    if not DOCS.exists():
        print(f"文档目录不存在: {DOCS}", file=sys.stderr)
        return 1

    sun_dir = DOCS / "向日葵"
    rice_dir = DOCS / "水稻"
    if not sun_dir.exists() or not rice_dir.exists():
        print("缺少 向日葵/ 或 水稻/ 目录", file=sys.stderr)
        return 1

    food_traits = parse_overview_traits(sun_dir / "食葵" / "00-食葵总览.md", "food")
    oil_traits = parse_overview_traits(sun_dir / "油葵" / "00-油葵总览.md", "oil")
    mid_traits = parse_overview_traits(rice_dir / "中稻" / "00-南方中稻总览.md", "mid_rice")
    sun_pheno = parse_phenology(sun_dir / "20-生育期说明.md")
    rice_pheno = parse_phenology(rice_dir / "20-生育期说明.md")

    sun_stages = [
        ("S0", "播种前期", "S0-播种前期.md", 0),
        ("S1", "播种期", "S1-播种期.md", 1),
        ("S2", "苗期", "S2-苗期.md", 2),
        ("S3", "现蕾期", "S3-现蕾期.md", 3),
        ("S4", "开花期", "S4-开花期.md", 4),
        ("S5", "灌浆成熟期", "S5-灌浆成熟期.md", 5),
    ]
    rice_stages = [
        ("S0", "秧田准备期", "S0-秧田准备期.md", 0),
        ("S1", "萌发期", "S1-萌发期.md", 1),
        ("S2", "幼苗期", "S2-幼苗期.md", 2),
        ("S3", "大田准备期", "S3-大田准备期.md", 3),
        ("S4", "返青期", "S4-返青期.md", 4),
        ("S5", "分蘖期", "S5-分蘖期.md", 5),
        ("S6", "拔节期", "S6-拔节期.md", 6),
        ("S7", "孕穗期", "S7-孕穗期.md", 7),
        ("S8", "抽穗扬花至灌浆期", "S8-抽穗扬花至灌浆期.md", 8),
    ]

    all_tasks: list[dict[str, str]] = []
    for use_folder, use_code in [("食葵", "FOOD"), ("油葵", "OIL")]:
        for md in sorted((sun_dir / use_folder).glob("S*-*.md")):
            all_tasks.extend(parse_stage_tasks(md, use_code))
    for md in sorted((rice_dir / "中稻").glob("S*-*.md")):
        all_tasks.extend(parse_stage_tasks(md, "MID"))

    lines: list[str] = [
        "-- Purpose: sunflower + rice KG from Desktop 种子/ (idempotent upsert).",
        "-- Module: apps.agri_kg.db.seed",
        "-- Public: ods.kg_node / crop / crop_stage_rules / mgmt_task",
        "-- Generated by scripts/sync_sunflower_rice.py — do not hand-edit",
        "",
        "-- Clean prior sunflower/rice rows (keep corn intact)",
        "DELETE FROM ods.mgmt_task WHERE use_code IN ('FOOD', 'OIL', 'MID');",
        "DELETE FROM ods.crop_stage_rules WHERE crop_id LIKE 'SUNFLOWER%' OR crop_id LIKE 'RICE%';",
        "DELETE FROM dws.standard_catalog WHERE crop_id LIKE 'SUNFLOWER%' OR crop_id LIKE 'RICE%';",
        "DELETE FROM ods.crop WHERE crop_id LIKE 'SUNFLOWER%' OR crop_id LIKE 'RICE%';",
        "DELETE FROM ods.kg_node WHERE node_id LIKE 'SUNFLOWER%' OR node_id LIKE 'RICE%';",
        "",
        "-- ── 向日葵树 ──",
        "INSERT INTO ods.kg_node (node_id, parent_id, node_type, node_code, node_name, folder_path, sort_order, meta) VALUES",
        "('SUNFLOWER', NULL, 'crop', 'SUNFLOWER', '向日葵', '向日葵', 10,",
        " " + sql_json({"doc": "00-向日葵知识图谱.md"}) + "),",
        "('SUNFLOWER_FOOD', 'SUNFLOWER', 'use', 'FOOD', '食葵', '向日葵/食葵', 1,",
        " " + sql_json({"doc": "食葵/00-食葵总览.md", **food_traits}) + "),",
        "('SUNFLOWER_OIL', 'SUNFLOWER', 'use', 'OIL', '油葵', '向日葵/油葵', 2,",
        " " + sql_json({"doc": "油葵/00-油葵总览.md", **oil_traits}) + ");",
        "",
    ]

    emit_mgmt_nodes(
        lines,
        prefix="SUNFLOWER",
        parent_expr="",
        folder_prefix="向日葵",
        stages=sun_stages,
        phenology=sun_pheno,
        use_pairs=[("FOOD", "食葵"), ("OIL", "油葵")],
    )

    lines.extend(
        [
            "-- ── 水稻树 ──",
            "INSERT INTO ods.kg_node (node_id, parent_id, node_type, node_code, node_name, folder_path, sort_order, meta) VALUES",
            "('RICE', NULL, 'crop', 'RICE', '水稻', '水稻', 20,",
            " " + sql_json({"doc": "00-水稻知识图谱.md"}) + "),",
            "('RICE_MID', 'RICE', 'use', 'MID', '南方中稻', '水稻/中稻', 1,",
            " " + sql_json({"doc": "中稻/00-南方中稻总览.md", **mid_traits}) + ");",
            "",
        ]
    )
    emit_mgmt_nodes(
        lines,
        prefix="RICE_MID",
        parent_expr="RICE_MID",
        folder_prefix="水稻/中稻",
        stages=rice_stages,
        phenology=rice_pheno,
        use_pairs=None,
    )

    lines.extend(
        [
            "-- ── crop 主数据（匹配 / 图谱根）──",
            "INSERT INTO ods.crop (crop_id, crop_name, variety, use_code, parent_crop_id, variety_traits, growth_stages) VALUES",
            "('SUNFLOWER', '向日葵', NULL, NULL, NULL, '{}'::jsonb, '[]'::jsonb),",
            f"('SUNFLOWER_FOOD', '向日葵', '食葵', 'FOOD', 'SUNFLOWER', {sql_json(food_traits)}, "
            "'[\"S0\",\"S1\",\"S2\",\"S3\",\"S4\",\"S5\"]'::jsonb),",
            f"('SUNFLOWER_OIL', '向日葵', '油葵', 'OIL', 'SUNFLOWER', {sql_json(oil_traits)}, "
            "'[\"S0\",\"S1\",\"S2\",\"S3\",\"S4\",\"S5\"]'::jsonb),",
            "('RICE', '水稻', NULL, NULL, NULL, '{}'::jsonb, '[]'::jsonb),",
            f"('RICE_MID', '水稻', '南方中稻', 'MID', 'RICE', {sql_json(mid_traits)}, "
            "'[\"S0\",\"S1\",\"S2\",\"S3\",\"S4\",\"S5\",\"S6\",\"S7\",\"S8\"]'::jsonb)",
            "ON CONFLICT (crop_id) DO UPDATE SET",
            "    crop_name = EXCLUDED.crop_name,",
            "    variety = EXCLUDED.variety,",
            "    use_code = EXCLUDED.use_code,",
            "    parent_crop_id = EXCLUDED.parent_crop_id,",
            "    variety_traits = EXCLUDED.variety_traits,",
            "    growth_stages = EXCLUDED.growth_stages;",
            "",
            "-- 管理阶段规则（匹配 UI；物候/积温写入 risk_notes）",
        ]
    )

    emit_stage_rules(
        lines,
        crop_id_expr="SUNFLOWER_FOOD",
        use_code="FOOD",
        rule_prefix="CSR_FOOD_",
        stages=sun_stages,
        phenology=sun_pheno,
    )
    emit_stage_rules(
        lines,
        crop_id_expr="SUNFLOWER_OIL",
        use_code="OIL",
        rule_prefix="CSR_OIL_",
        stages=sun_stages,
        phenology=sun_pheno,
    )
    emit_stage_rules(
        lines,
        crop_id_expr="RICE_MID",
        use_code="MID",
        rule_prefix="CSR_MID_",
        stages=rice_stages,
        phenology=rice_pheno,
    )

    lines.append("-- 防御性农事任务（含管理要点/风险/验收/预警，对齐玉米字段丰富度）")
    emit_tasks(lines, all_tasks)
    lines.append("")

    OUT.write_text("\n".join(lines) + "\n", encoding="utf-8")
    print(
        f"tasks={len(all_tasks)} pheno_sun={len(sun_pheno)} pheno_rice={len(rice_pheno)} "
        f"-> {OUT}"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
