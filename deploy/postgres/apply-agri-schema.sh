#!/bin/sh
# Purpose: versioned agri migrations + one-time seeds into shared Postgres.
# Module: deploy.postgres
# Public: compose service agri-schema entrypoint

set -eu

PGHOST="${PGHOST:-db}"
PGPORT="${PGPORT:-5432}"
PGUSER="${POSTGRES_USER:?}"
PGPASSWORD="${POSTGRES_PASSWORD:?}"
PGDATABASE="${POSTGRES_DB:?}"
AGRI_APPLY_SEED="${AGRI_APPLY_SEED:-1}"
export PGHOST PGPORT PGUSER PGPASSWORD PGDATABASE

MIG_DIR="${MIG_DIR:-/migrations}"
SEED_DIR="${SEED_DIR:-/seed}"

echo "waiting for postgres at ${PGHOST}:${PGPORT}..."
until pg_isready -q; do
  sleep 1
done

psql -v ON_ERROR_STOP=1 <<'SQL'
CREATE SCHEMA IF NOT EXISTS agri_meta;
CREATE TABLE IF NOT EXISTS agri_meta.schema_migrations (
    version     VARCHAR(64) PRIMARY KEY,
    description TEXT NOT NULL DEFAULT '',
    applied_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE TABLE IF NOT EXISTS agri_meta.seed_migrations (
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
  table="agri_meta.schema_migrations"
  if [ "$kind" = "seed" ]; then
    table="agri_meta.seed_migrations"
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

echo "agri migrations ← ${MIG_DIR}"
for f in $(ls "${MIG_DIR}"/V*.sql 2>/dev/null | sort); do
  apply_one schema "${f}"
done

if [ "${AGRI_APPLY_SEED}" = "1" ] || [ "${AGRI_APPLY_SEED}" = "true" ]; then
  # Existing demo DB already has KG data: record current seed files as applied
  # so S002 (structure rewrite) does not wipe a healthy volume on first upgrade.
  seed_count="$(psql -tAc "SELECT count(*) FROM agri_meta.seed_migrations")"
  kg_count="$(psql -tAc "SELECT count(*) FROM information_schema.tables WHERE table_schema='ods' AND table_name='kg_node'")"
  if [ "${seed_count}" = "0" ] && [ "${kg_count}" = "1" ]; then
    has_grain="$(psql -tAc "SELECT 1 FROM ods.kg_node WHERE node_id = 'CORN_GRAIN' LIMIT 1")"
    if [ "${has_grain}" = "1" ]; then
      echo "baseline seed ledger (existing CORN_GRAIN tree detected)"
      for f in $(ls "${SEED_DIR}"/S*.sql 2>/dev/null | sort); do
        base="$(basename "$f")"
        version="${base%%.sql}"
        desc="$(echo "$version" | sed 's/^S[0-9]*__//;s/_/ /g')"
        psql -v ON_ERROR_STOP=1 -c \
          "INSERT INTO agri_meta.seed_migrations (version, description)
           VALUES ('${version}', 'baselined: ${desc}')
           ON CONFLICT DO NOTHING"
      done
    fi
  fi

  echo "agri seeds ← ${SEED_DIR}"
  for f in $(ls "${SEED_DIR}"/S*.sql 2>/dev/null | sort); do
    apply_one seed "${f}"
  done
else
  echo "AGRI_APPLY_SEED=${AGRI_APPLY_SEED} — skip seeds"
fi

echo "agri schema apply done"
psql -tAc "SELECT 'migrations=' || count(*)::text FROM agri_meta.schema_migrations;"
psql -tAc "SELECT 'seeds=' || count(*)::text FROM agri_meta.seed_migrations;"
