#!/usr/bin/env bash
# Purpose: static lint — block retired schema "flow.*" DML in task-center seeds (S001-class).
# Module: deploy.scripts
# Public: ./deploy/scripts/lint-flow-seeds.sh

set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
SEED_DIR="${1:-$ROOT/apps/task-center/db/seed}"

# Relations retired by V003__tc_task_system (must not appear as live SQL in seeds).
RETIRED_RE='(DELETE[[:space:]]+FROM|INSERT[[:space:]]+INTO|UPDATE|FROM|JOIN)[[:space:]]+flow\.(run_node|run|edge_def|node_def|template|project)\b'

echo "==> lint flow seeds in ${SEED_DIR}"
fail=0
shopt -s nullglob
for f in "${SEED_DIR}"/S*.sql; do
  base="$(basename "$f")"
  # Strip SQL line comments then scan — comments may mention flow.* in docs.
  hits="$(
    sed -E 's/--.*$//' "$f" \
      | tr '\n' ' ' \
      | grep -Eio "${RETIRED_RE}" \
      || true
  )"
  if [[ -n "${hits}" ]]; then
    echo "FAIL ${base}: references retired flow.* tables:"
    echo "  ${hits}"
    fail=1
  else
    echo "  ok ${base}"
  fi
done
shopt -u nullglob

if [[ "${fail}" -ne 0 ]]; then
  echo "lint-flow-seeds: replace retired flow.* seeds with stubs (see S001/S002) or move data to tc.*"
  exit 1
fi
echo "lint-flow-seeds: pass"
