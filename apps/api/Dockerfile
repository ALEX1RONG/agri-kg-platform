# Purpose: API image — dev target with hot reload; prod target is lean runtime.
# Module: apps.api
# Public: container entry for compose service `api`

FROM python:3.12-slim AS base
WORKDIR /app
ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    UV_COMPILE_BYTECODE=1 \
    UV_LINK_MODE=copy
RUN pip install --no-cache-dir uv

FROM base AS deps
COPY pyproject.toml uv.lock ./
RUN uv sync --frozen --no-dev

FROM base AS dev
COPY --from=deps /app/.venv /app/.venv
ENV PATH="/app/.venv/bin:$PATH"
COPY pyproject.toml uv.lock ./
COPY app ./app
RUN uv sync --frozen --no-dev
# BIND_HOST must be set in compose/env (container listen address)
CMD ["sh", "-c", "uvicorn app.main:app --host ${BIND_HOST} --port ${API_PORT} --reload"]

FROM base AS prod
COPY --from=deps /app/.venv /app/.venv
ENV PATH="/app/.venv/bin:$PATH"
COPY app ./app
CMD ["sh", "-c", "uvicorn app.main:app --host ${BIND_HOST} --port ${API_PORT}"]