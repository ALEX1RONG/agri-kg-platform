#!/usr/bin/env bash
# Purpose: stop AI Native screen stack on deploy host.
# Module: deploy.screen.scripts
# Public: ./scripts/stop.sh

set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
docker compose --env-file .env down
