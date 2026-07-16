#!/usr/bin/env bash
# scripts/restart.sh — 清理并用国内镜像源重建启动
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

if [[ ! -f .env ]]; then
  cp .env.example .env
  echo "已创建 .env"
fi

# shellcheck disable=SC1091
source .env 2>/dev/null || true
PREFIX="${DOCKER_MIRROR_PREFIX:-docker.m.daocloud.io/library/}"
echo "Docker 镜像前缀: ${PREFIX:-（官方 Hub + 本地加速器）}"
echo "pip 源: ${PIP_INDEX_URL:-https://mirrors.aliyun.com/pypi/simple/}"

echo "==> 停止旧容器..."
docker compose down --remove-orphans 2>/dev/null || true

echo "==> 拉取 postgres / adminer ..."
docker compose pull postgres adminer

echo "==> 构建 API ..."
docker compose build api

echo "==> 启动 ..."
docker compose up -d

echo "==> 等待 API ..."
for i in $(seq 1 40); do
  if curl -sf "http://127.0.0.1:${API_PUBLISH_PORT:-18080}/health" >/dev/null 2>&1; then
    echo ""
    echo "✅ 已就绪"
    echo "   Dashboard  http://127.0.0.1:${API_PUBLISH_PORT:-18080}/dashboard"
    echo "   Adminer    http://127.0.0.1:${ADMINER_PUBLISH_PORT:-18081}"
    docker compose ps
    exit 0
  fi
  sleep 2
  printf "."
done

echo ""
echo "⚠️  未响应，请查看: docker compose logs postgres api"
docker compose ps
exit 1
