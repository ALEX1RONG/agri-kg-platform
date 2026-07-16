#!/bin/sh
# Purpose: apply plib DDL (ledger) then upsert content/*.md into Postgres.
# Module: deploy.postgres
# Public: compose service plib-schema entrypoint

set -eu

PGHOST="${PGHOST:-db}"
PGPORT="${PGPORT:-5432}"
PGUSER="${POSTGRES_USER:?}"
PGPASSWORD="${POSTGRES_PASSWORD:?}"
PGDATABASE="${POSTGRES_DB:?}"
export PGHOST PGPORT PGUSER PGPASSWORD PGDATABASE

MIG_DIR="${MIG_DIR:-/migrations}"
CONTENT_DIR="${PLIB_CONTENT_DIR:-/content}"
SEED_PY="${SEED_PY:-/seed/seed_from_content.py}"

echo "waiting for postgres at ${PGHOST}:${PGPORT}..."
until pg_isready -q; do
  sleep 1
done

psql -v ON_ERROR_STOP=1 <<'SQL'
CREATE SCHEMA IF NOT EXISTS plib_meta;
CREATE TABLE IF NOT EXISTS plib_meta.schema_migrations (
    version     VARCHAR(64) PRIMARY KEY,
    description TEXT NOT NULL DEFAULT '',
    applied_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);
SQL

echo "plib migrations ← ${MIG_DIR}"
for f in $(ls "${MIG_DIR}"/V*.sql 2>/dev/null | sort); do
  base="$(basename "$f")"
  version="${base%%.sql}"
  applied="$(psql -tAc "SELECT 1 FROM plib_meta.schema_migrations WHERE version = '${version}'")"
  if [ "${applied}" = "1" ]; then
    echo "  skip schema ${version}"
    continue
  fi
  echo "  apply schema ${version}"
  psql -v ON_ERROR_STOP=1 -f "${f}"
  desc="$(echo "$version" | sed 's/^V[0-9]*__//;s/_/ /g')"
  psql -v ON_ERROR_STOP=1 -c \
    "INSERT INTO plib_meta.schema_migrations (version, description) VALUES ('${version}', '${desc}')"
done

export PLIB_CONTENT_DIR="${CONTENT_DIR}"
echo "plib content upsert ← ${CONTENT_DIR}"
python3 "${SEED_PY}"

echo "plib schema apply done"
