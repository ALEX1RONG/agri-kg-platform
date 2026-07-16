# Purpose: asyncpg-less psycopg pool helpers for plib catalog queries.
# Module: apps.prompt-library.api
# Public: get_pool, close_pool

from __future__ import annotations

from psycopg_pool import AsyncConnectionPool

from config import settings

_pool: AsyncConnectionPool | None = None


async def get_pool() -> AsyncConnectionPool:
    global _pool
    if _pool is None:
        conninfo = (
            f"host={settings.postgres_host} "
            f"port={settings.postgres_port} "
            f"user={settings.postgres_user} "
            f"password={settings.postgres_password} "
            f"dbname={settings.postgres_db}"
        )
        _pool = AsyncConnectionPool(conninfo=conninfo, min_size=1, max_size=8, open=False)
        await _pool.open()
    return _pool


async def close_pool() -> None:
    global _pool
    if _pool is not None:
        await _pool.close()
        _pool = None
