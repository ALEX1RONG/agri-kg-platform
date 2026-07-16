#!/bin/sh
# Purpose: apply flow DDL + demo seeds into shared Postgres.
# Module: deploy.postgres
# Public: compose service flow-schema entrypoint

set -eu

PGHOST="${PGHOST:-db}"
PGPORT="${PGPORT:-5432}"
PGUSER="${POSTGRES_USER:?}"
PGPASSWORD="${POSTGRES_PASSWORD:?}"
PGDATABASE="${POSTGRES_DB:?}"
FLOW_APPLY_SEED="${FLOW_APPLY_SEED:-1}"
export PGHOST PGPORT PGUSER PGPASSWORD PGDATABASE

MIG_DIR="${MIG_DIR:-/migrations}"
SEED_DIR="${SEED_DIR:-/seed}"

echo "waiting for postgres at ${PGHOST}:${PGPORT}..."
until pg_isready -q; do
  sleep 1
done

psql -v ON_ERROR_STOP=1 <<'SQL'
CREATE SCHEMA IF NOT EXISTS flow_meta;
CREATE TABLE IF NOT EXISTS flow_meta.schema_migrations (
    version     VARCHAR(64) PRIMARY KEY,
    description TEXT NOT NULL DEFAULT '',
    applied_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE TABLE IF NOT EXISTS flow_meta.seed_migrations (
    version     VARCHAR(64) PRIMARY KEY,
    description TEXT NOT NULL DEFAULT '',
    applied_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);
SQL

apply_one() {
  kind="$1"
  file="$2"
  base="$(basename "$file")"
  version="${base%%.sql}"
  table="flow_meta.schema_migrations"
  if [ "$kind" = "seed" ]; then
    table="flow_meta.seed_migrations"
  fi
  applied="$(psql -tAc "SELECT 1 FROM ${table} WHERE version = '${version}'")"
  if [ "${applied}" = "1" ]; then
    echo "  skip ${kind} ${version}"
    return 0
  fi
  echo "  apply ${kind} ${version}"
  psql -v ON_ERROR_STOP=1 -f "${file}"
  desc="$(echo "$version" | sed 's/^V[0-9]*__//;s/^S[0-9]*__//;s/_/ /g')"
  psql -v ON_ERROR_STOP=1 -c \
    "INSERT INTO ${table} (version, description) VALUES ('${version}', '${desc}')"
}

echo "flow migrations ← ${MIG_DIR}"
for f in $(ls "${MIG_DIR}"/V*.sql 2>/dev/null | sort); do
  apply_one schema "${f}"
done

if [ "${FLOW_APPLY_SEED}" = "1" ] || [ "${FLOW_APPLY_SEED}" = "true" ]; then
  echo "flow seeds ← ${SEED_DIR}"
  for f in $(ls "${SEED_DIR}"/S*.sql 2>/dev/null | sort); do
    apply_one seed "${f}"
  done
fi

echo "flow schema apply done"
