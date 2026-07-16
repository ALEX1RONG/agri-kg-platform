#!/usr/bin/env bash
# Purpose: local schema/seed smoke — lint + apply + row/API checks (catch S001-class flips).
# Module: deploy.scripts
# Public: ./deploy/scripts/smoke-schema.sh
#
# Requires: docker compose stack with healthy `db` (and optional flow-api for HTTP checks).

set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$ROOT"

FLOW_HOST_PORT="${HOST_FLOW_API_PORT:-18091}"
FLOW_BASE="${FLOW_SMOKE_BASE_URL:-http://127.0.0.1:${FLOW_HOST_PORT}}"

echo "==> 1/4 lint retired flow.* seed DML"
bash "$ROOT/deploy/scripts/lint-flow-seeds.sh"

echo "==> 2/4 apply agri-schema + flow-schema (fail hard)"
docker compose run --rm agri-schema
docker compose run --rm flow-schema

echo "==> 3/4 SQL assertions (village / plot / plot_link)"
docker compose exec -T db sh -c \
  'psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB"' <<'SQL'
DO $$
DECLARE
  n_vil INT;
  n_plot INT;
  n_link INT;
  n_task_plot INT;
BEGIN
  SELECT count(*) INTO n_vil FROM tc.village;
  SELECT count(*) INTO n_plot FROM tc.plot;
  SELECT count(*) INTO n_link FROM agri_meta.plot_link WHERE status IN ('active', 'provisional');
  SELECT count(*) INTO n_task_plot FROM tc.task WHERE plot_id IS NOT NULL;

  IF n_vil < 4 THEN
    RAISE EXCEPTION 'smoke: tc.village count=% (want >= 4)', n_vil;
  END IF;
  IF n_plot < 8 THEN
    RAISE EXCEPTION 'smoke: tc.plot count=% (want >= 8)', n_plot;
  END IF;
  IF n_link < 1 THEN
    RAISE EXCEPTION 'smoke: agri_meta.plot_link count=% (want >= 1)', n_link;
  END IF;
  IF n_task_plot < 1 THEN
    RAISE EXCEPTION 'smoke: tc.task with plot_id count=% (want >= 1)', n_task_plot;
  END IF;

  RAISE NOTICE 'smoke sql ok villages=% plots=% links=% tasks_with_plot=%',
    n_vil, n_plot, n_link, n_task_plot;
END $$;
SQL

echo "==> 4/4 HTTP smoke (flow-api, optional if down)"
if curl -sfS --max-time 5 "${FLOW_BASE}/health" >/dev/null 2>&1 \
  || curl -sfS --max-time 5 "${FLOW_BASE}/v1/projects" >/dev/null 2>&1; then
  curl -sfS --max-time 8 "${FLOW_BASE}/v1/projects/deling-shan" \
    | python3 -c '
import json,sys
d=json.load(sys.stdin)
vs=d.get("villages") or []
assert len(vs) >= 4, f"villages={len(vs)}"
print("http ok project", d.get("title"), "villages", len(vs))
'
else
  echo "  skip HTTP (flow-api not reachable at ${FLOW_BASE})"
fi

echo "smoke-schema: pass"
