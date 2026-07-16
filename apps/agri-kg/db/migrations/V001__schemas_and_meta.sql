-- Purpose: agri namespace schemas + migration ledger.
-- Module: apps.agri_kg.db.migrations
-- Public: ods / dws / ads / mock_tsdb / agri_meta

CREATE SCHEMA IF NOT EXISTS agri_meta;
CREATE SCHEMA IF NOT EXISTS ods;
CREATE SCHEMA IF NOT EXISTS dws;
CREATE SCHEMA IF NOT EXISTS ads;
CREATE SCHEMA IF NOT EXISTS mock_tsdb;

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

COMMENT ON SCHEMA agri_meta IS 'Schema/seed apply ledger — Compose agri-schema only';
COMMENT ON SCHEMA ods IS 'Operational knowledge master: plots, crops, KG tree, stage rules';
COMMENT ON SCHEMA dws IS 'Derived warehouse: standard rule tables, crop instance state, catalog';
COMMENT ON SCHEMA ads IS 'Application decision audit logs (match/decision events)';
COMMENT ON SCHEMA mock_tsdb IS 'Demo stand-in for an external time-series store';
