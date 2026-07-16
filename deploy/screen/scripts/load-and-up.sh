#!/usr/bin/env bash
# Purpose: decrypt image bundle, docker load, compose up (server; no source).
# Module: deploy.screen.scripts
# Public: ./scripts/load-and-up.sh [bundle.enc]

set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

if [[ ! -f .env ]]; then
  echo "缺少 .env — 先: cp .env.example .env 并填写密码/端口/密钥"
  exit 1
fi

# shellcheck disable=SC1091
set -a && source .env && set +a

ENC="${1:-}"
if [[ -z "$ENC" ]]; then
  ENC="$(ls -1t images/*.tar.enc 2>/dev/null | head -1 || true)"
fi
if [[ -z "$ENC" || ! -f "$ENC" ]]; then
  # allow basename only
  if [[ -n "${1:-}" && -f "images/$1" ]]; then
    ENC="images/$1"
  else
    echo "未找到加密包 images/*.tar.enc"
    exit 1
  fi
fi

KEY_FILE="${BUNDLE_KEY_FILE:-./secrets/bundle.key}"
if [[ ! -f "$KEY_FILE" ]]; then
  echo "缺解密密钥: $KEY_FILE"
  exit 1
fi

mkdir -p volumes/postgres/data images secrets
TMP="$(mktemp /tmp/n17-bundle.XXXXXX.tar)"
cleanup() { rm -f "$TMP"; }
trap cleanup EXIT

echo "==> decrypt $ENC"
openssl enc -d -aes-256-cbc -pbkdf2 \
  -in "$ENC" -out "$TMP" -pass "file:${KEY_FILE}"

echo "==> docker load"
docker load -i "$TMP"

echo "==> ensure image env tags"
: "${IMAGE_API:=n17/api:runtime}"
: "${IMAGE_WEB:=n17/web:runtime}"
: "${IMAGE_AGRI_API:=n17/agri-api:runtime}"
: "${IMAGE_AGRI_SCHEMA:=n17/agri-schema:runtime}"
: "${IMAGE_PLIB_API:=n17/plib-api:runtime}"
: "${IMAGE_PLIB_SCHEMA:=n17/plib-schema:runtime}"
: "${IMAGE_FLOW_API:=n17/flow-api:runtime}"
: "${IMAGE_FLOW_SCHEMA:=n17/flow-schema:runtime}"

echo "==> agri-schema + plib-schema + flow-schema then stack (fail hard)"
# Do not swallow schema errors — retired seed DML (S001-class) must stop the roll.
docker compose --env-file .env run --rm agri-schema
docker compose --env-file .env run --rm plib-schema
docker compose --env-file .env run --rm flow-schema
docker compose --env-file .env up -d

echo "==> status"
docker compose --env-file .env ps
echo "Web: http://$(hostname -I | awk '{print $1}'):${HOST_WEB_PORT}/agri"
echo "Prompt Library: http://$(hostname -I | awk '{print $1}'):${HOST_WEB_PORT}/prompt-library"
echo "Task Center: http://$(hostname -I | awk '{print $1}'):${HOST_WEB_PORT}/task-center"
echo "HTTPS: https://test-agri.zfumf.com/task-center"
