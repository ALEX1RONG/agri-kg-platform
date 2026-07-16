#!/usr/bin/env bash
# Purpose: generate AES key for encrypted image bundles (local + server secrets).
# Module: deploy.scripts
# Public: ./deploy/scripts/gen-bundle-key.sh

set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
OUT_DIR="${1:-$ROOT/deploy/screen/secrets}"
mkdir -p "$OUT_DIR"
KEY="$OUT_DIR/bundle.key"
if [[ -f "$KEY" ]]; then
  echo "exists: $KEY (skip)"
  exit 0
fi
openssl rand -base64 32 > "$KEY"
chmod 600 "$KEY"
echo "wrote $KEY"
echo "Copy to server: scp $KEY root@HOST:/data/ai_services/ai_native_screen/secrets/bundle.key"
