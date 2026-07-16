# Purpose: liveness/readiness endpoints for compose health and probes.
# Module: apps.api.routers.health
# Public: router

from fastapi import APIRouter

router = APIRouter(tags=["health"])


@router.get("/healthz")
def healthz() -> dict[str, str]:
    return {"status": "ok"}
