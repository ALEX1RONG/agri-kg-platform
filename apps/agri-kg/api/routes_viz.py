"""
routes_viz.py — 可视化 API 路由
模块：api
职责：概览、图谱 JSON、Dashboard 页面（3D 默认 / 2D 归档）
"""

from pathlib import Path
import os

from fastapi import APIRouter, HTTPException
from fastapi.responses import FileResponse, RedirectResponse
from fastapi.staticfiles import StaticFiles

from db import get_pool
from viz_graph import build_crop_graph, fetch_overview

router = APIRouter(tags=["visualization"])

_STATIC_DIR = Path(__file__).resolve().parent / "static"


@router.get("/dashboard")
async def dashboard_page():
    """React dashboard lives on web; keep API route as convenience redirect."""
    web = os.getenv("WEB_PUBLIC_BASE_URL", "").rstrip("/")
    if web:
        return RedirectResponse(url=f"{web}/agri", status_code=307)
    path = _STATIC_DIR / "dashboard.html"
    if not path.exists():
        raise HTTPException(status_code=404, detail="dashboard not found")
    return FileResponse(path, media_type="text/html; charset=utf-8")


@router.get("/dashboard-2d")
async def dashboard_2d_page():
    """Archived vis-network 2D dashboard (pre-3D trial)."""
    path = _STATIC_DIR / "dashboard-2d.html"
    if not path.exists():
        raise HTTPException(status_code=404, detail="dashboard-2d not found")
    return FileResponse(path, media_type="text/html; charset=utf-8")


@router.get("/v1/overview")
async def overview():
    pool = await get_pool()
    async with pool.acquire() as conn:
        return await fetch_overview(conn)


@router.get("/v1/graph/{crop_id}")
async def crop_graph(crop_id: str):
    pool = await get_pool()
    async with pool.acquire() as conn:
        data = await build_crop_graph(conn, crop_id)
    if data.get("error"):
        raise HTTPException(status_code=404, detail=data)
    return data


def mount_static(app) -> None:
    """Mount /static for dashboard.css / dashboard-3d.js."""
    app.mount("/static", StaticFiles(directory=str(_STATIC_DIR)), name="agri_static")
