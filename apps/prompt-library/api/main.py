# Purpose: FastAPI entry for Prompt Library catalog API.
# Module: apps.prompt-library.api
# Public: app

from contextlib import asynccontextmanager

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from config import settings
from db import close_pool, get_pool
from routes_catalog import router as catalog_router


@asynccontextmanager
async def lifespan(_app: FastAPI):
    await get_pool()
    yield
    await close_pool()


app = FastAPI(
    title="Prompt Library",
    description="AIoT fill-frame prompt museum (Postgres plib)",
    lifespan=lifespan,
)

_cors = [o.strip() for o in settings.cors_origins.split(",") if o.strip()]
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"] if _cors == ["*"] else _cors,
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

app.include_router(catalog_router)


@app.get("/health")
async def health() -> dict:
    pool = await get_pool()
    async with pool.connection() as conn:
        async with conn.cursor() as cur:
            await cur.execute("SELECT 1")
            await cur.fetchone()
            await cur.execute("SELECT count(*) FROM plib.prompt WHERE status = 'active'")
            row = await cur.fetchone()
    return {"status": "ok", "db": True, "prompts": int(row[0]) if row else 0}
