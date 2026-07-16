# Purpose: FastAPI application entry — health and root router wire-up.
# Module: apps.api
# Public: ASGI `app` for Uvicorn.

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from app.config import get_settings
from app.routers import health

settings = get_settings()

app = FastAPI(title="n17-api", version="0.1.0")
app.add_middleware(
    CORSMiddleware,
    allow_origins=settings.cors_origins,
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)
app.include_router(health.router)


@app.get("/")
def root() -> dict[str, str]:
    return {"service": "n17-api", "env": settings.app_env}
