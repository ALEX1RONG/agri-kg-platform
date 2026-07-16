"""
main.py — FastAPI 入口
模块：api
职责：健康检查、农事建议匹配演示接口；允许 React web 跨域调用
"""

from contextlib import asynccontextmanager
import os

from fastapi import FastAPI, HTTPException
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel, Field

from db import close_pool, get_pool
from matcher import list_match_options, run_match, run_scenario_match
from config import API_HOST, API_PORT
from routes_viz import mount_static, router as viz_router


@asynccontextmanager
async def lifespan(_app: FastAPI):
    await get_pool()
    yield
    await close_pool()


app = FastAPI(
    title="Agri Knowledge Graph MVP",
    description="农业知识图谱标准库匹配演示 — 时序读 mock，决策来自 std_{crop_id}",
    lifespan=lifespan,
)

# Browser React (web:5173) → agri-api can be cross-origin without Vite proxy
_cors_raw = os.getenv("CORS_ORIGINS", "*").strip()
_cors_origins = ["*"] if _cors_raw == "*" else [o.strip() for o in _cors_raw.split(",") if o.strip()]
app.add_middleware(
    CORSMiddleware,
    allow_origins=_cors_origins,
    allow_credentials=False,
    allow_methods=["*"],
    allow_headers=["*"],
)

app.include_router(viz_router)
mount_static(app)


@app.get("/")
async def root():
    return {"message": "农业知识图谱 API", "dashboard": "/dashboard", "docs": "/docs"}


class MatchRequest(BaseModel):
    plot_id: str = Field(..., examples=["PLOT_DEMO_001"])


class ScenarioMatchRequest(BaseModel):
    crop_id: str = Field(..., examples=["CORN_GRAIN"], description="种子/用途 ID")
    stage_code: str = Field(..., examples=["VT"], description="墒情阶段 VE-R6，或管理阶段 S0–S8")
    soil_moisture: float | None = Field(22.5, examples=[22.5], description="土壤湿度 %（墒情匹配必填）")
    soil_temp: float | None = Field(None, examples=[26.8], description="土壤温度 °C")
    soil_ph: float | None = Field(None, examples=[6.5], description="土壤 pH")
    rain_days_forecast: int | None = Field(None, examples=[0])
    soil_ec: float | None = None
    rain_mm_24h: float | None = None
    irrigation_type: int | None = Field(1, description="灌溉类型，匹配 scope 用")


@app.get("/health")
async def health():
    pool = await get_pool()
    async with pool.acquire() as conn:
        ok = await conn.fetchval("SELECT 1")
    return {"status": "ok", "db": ok == 1}


@app.get("/v1/advice/options")
async def advice_options():
    return await list_match_options()


@app.post("/v1/advice/scenario")
async def advice_scenario(body: ScenarioMatchRequest):
    result = await run_scenario_match(
        crop_id=body.crop_id,
        stage_code=body.stage_code,
        metrics={
            "soil_moisture": body.soil_moisture,
            "soil_temp": body.soil_temp,
            "soil_ph": body.soil_ph,
            "rain_days_forecast": body.rain_days_forecast,
            "soil_ec": body.soil_ec,
            "rain_mm_24h": body.rain_mm_24h,
        },
        irrigation_type=body.irrigation_type,
    )
    if result.get("error") == "crop_not_found":
        raise HTTPException(status_code=404, detail=result)
    if result.get("error") == "no_standard_table":
        raise HTTPException(status_code=400, detail=result)
    return result


@app.post("/v1/advice/match")
async def advice_match(body: MatchRequest):
    result = await run_match(body.plot_id)
    if result.get("error") == "plot_not_found":
        raise HTTPException(status_code=404, detail=result)
    return result


@app.get("/v1/advice/match/{plot_id}")
async def advice_match_get(plot_id: str):
    result = await run_match(plot_id)
    if result.get("error") == "plot_not_found":
        raise HTTPException(status_code=404, detail=result)
    return result


if __name__ == "__main__":
    import uvicorn

    uvicorn.run("main:app", host=API_HOST, port=API_PORT, reload=False)
