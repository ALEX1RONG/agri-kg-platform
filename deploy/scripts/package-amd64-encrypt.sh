#!/usr/bin/env bash
# Purpose: local amd64 multi-image build → docker save → AES encrypt → scp to test screen dir.
# Module: deploy.scripts
# Public: ./deploy/scripts/package-amd64-encrypt.sh [host]
#
# Prefer OCI-crypt via skopeo when available; always produces an openssl AES
# envelope of a docker-archive (works without registry / skopeo on either side).

set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$ROOT"

HOST="${1:-8.147.62.254}"
REMOTE_DIR="${REMOTE_DIR:-/data/ai_services/ai_native_screen}"
PLATFORM="${PLATFORM:-linux/amd64}"
TAG="${IMAGE_TAG:-$(date +%Y%m%d%H%M)}"
PREFIX="${IMAGE_PREFIX:-n17}"
KEY_FILE="${BUNDLE_KEY_FILE:-$ROOT/deploy/screen/secrets/bundle.key}"
STAGING="${STAGING:-$ROOT/.data/oci-bundle}"
BUNDLE_NAME="n17-images-${TAG}.tar"
ENC_NAME="${BUNDLE_NAME}.enc"

mkdir -p "$STAGING" "$(dirname "$KEY_FILE")"
if [[ ! -f "$KEY_FILE" ]]; then
  bash "$ROOT/deploy/scripts/gen-bundle-key.sh" "$(dirname "$KEY_FILE")"
fi

echo "==> preflight: lint flow seeds (block retired flow.* DML)"
bash "$ROOT/deploy/scripts/lint-flow-seeds.sh"

echo "==> build ${PLATFORM} images (tag :${TAG} and :runtime)"
# Use default docker driver so pre-pulled amd64 bases are reused (avoid buildkit hub timeouts)
docker build --platform "$PLATFORM" --target prod \
  -t "${PREFIX}/api:${TAG}" -t "${PREFIX}/api:runtime" \
  "$ROOT/apps/api"

docker build --platform "$PLATFORM" --target prod \
  --build-arg VITE_PUBLIC_API_BASE_URL=/api \
  --build-arg VITE_PUBLIC_AGRI_API_BASE_URL=/agri-api \
  --build-arg VITE_PUBLIC_PLIB_API_BASE_URL=/plib-api \
  --build-arg VITE_PUBLIC_FLOW_API_BASE_URL=/flow-api \
  -t "${PREFIX}/web:${TAG}" -t "${PREFIX}/web:runtime" \
  "$ROOT/apps/web"

docker build --platform "$PLATFORM" \
  -t "${PREFIX}/agri-api:${TAG}" -t "${PREFIX}/agri-api:runtime" \
  --build-arg PIP_INDEX_URL="${PIP_INDEX_URL:-https://mirrors.aliyun.com/pypi/simple/}" \
  "$ROOT/apps/agri-kg/api"

docker build --platform "$PLATFORM" \
  -f "$ROOT/deploy/Dockerfile.agri-schema" \
  -t "${PREFIX}/agri-schema:${TAG}" -t "${PREFIX}/agri-schema:runtime" \
  "$ROOT"

docker build --platform "$PLATFORM" \
  -t "${PREFIX}/plib-api:${TAG}" -t "${PREFIX}/plib-api:runtime" \
  --build-arg PIP_INDEX_URL="${PIP_INDEX_URL:-https://mirrors.aliyun.com/pypi/simple/}" \
  "$ROOT/apps/prompt-library/api"

docker build --platform "$PLATFORM" \
  -f "$ROOT/deploy/Dockerfile.plib-schema" \
  -t "${PREFIX}/plib-schema:${TAG}" -t "${PREFIX}/plib-schema:runtime" \
  --build-arg PIP_INDEX_URL="${PIP_INDEX_URL:-https://mirrors.aliyun.com/pypi/simple/}" \
  "$ROOT"

docker build --platform "$PLATFORM" \
  -t "${PREFIX}/flow-api:${TAG}" -t "${PREFIX}/flow-api:runtime" \
  --build-arg PIP_INDEX_URL="${PIP_INDEX_URL:-https://mirrors.aliyun.com/pypi/simple/}" \
  "$ROOT/apps/task-center/api"

docker build --platform "$PLATFORM" \
  -f "$ROOT/deploy/Dockerfile.flow-schema" \
  -t "${PREFIX}/flow-schema:${TAG}" -t "${PREFIX}/flow-schema:runtime" \
  "$ROOT"

echo "==> docker save → ${STAGING}/${BUNDLE_NAME}"
docker save \
  "${PREFIX}/api:runtime" \
  "${PREFIX}/web:runtime" \
  "${PREFIX}/agri-api:runtime" \
  "${PREFIX}/agri-schema:runtime" \
  "${PREFIX}/plib-api:runtime" \
  "${PREFIX}/plib-schema:runtime" \
  "${PREFIX}/flow-api:runtime" \
  "${PREFIX}/flow-schema:runtime" \
  postgres:16-alpine \
  -o "${STAGING}/${BUNDLE_NAME}"

echo "==> AES-256-CBC encrypt → ${ENC_NAME}"
openssl enc -aes-256-cbc -pbkdf2 -salt \
  -in "${STAGING}/${BUNDLE_NAME}" \
  -out "${STAGING}/${ENC_NAME}" \
  -pass "file:${KEY_FILE}"
rm -f "${STAGING}/${BUNDLE_NAME}"
if command -v sha256sum >/dev/null 2>&1; then
  sha256sum "${STAGING}/${ENC_NAME}" | tee "${STAGING}/${ENC_NAME}.sha256"
else
  shasum -a 256 "${STAGING}/${ENC_NAME}" | tee "${STAGING}/${ENC_NAME}.sha256"
fi


echo "==> sync deploy files + encrypted bundle to ${HOST}:${REMOTE_DIR}"
ssh "root@${HOST}" "mkdir -p ${REMOTE_DIR}/{images,secrets,volumes/postgres/data,scripts}"
scp "${STAGING}/${ENC_NAME}" "${STAGING}/${ENC_NAME}.sha256" \
  "root@${HOST}:${REMOTE_DIR}/images/"
scp "$KEY_FILE" "root@${HOST}:${REMOTE_DIR}/secrets/bundle.key"
ssh "root@${HOST}" "chmod 600 ${REMOTE_DIR}/secrets/bundle.key"

# Compose + env templates + remote scripts from repo
scp "$ROOT/deploy/screen/docker-compose.yml" "root@${HOST}:${REMOTE_DIR}/docker-compose.yml"
scp "$ROOT/deploy/screen/.env.example" "root@${HOST}:${REMOTE_DIR}/.env.example"
scp "$ROOT/deploy/screen/scripts/load-and-up.sh" "root@${HOST}:${REMOTE_DIR}/scripts/load-and-up.sh"
scp "$ROOT/deploy/screen/scripts/stop.sh" "root@${HOST}:${REMOTE_DIR}/scripts/stop.sh"
ssh "root@${HOST}" "chmod +x ${REMOTE_DIR}/scripts/*.sh"

echo "done. On server:"
echo "  cd ${REMOTE_DIR} && cp -n .env.example .env && \$EDITOR .env"
echo "  ./scripts/load-and-up.sh ${ENC_NAME}"
