-- Purpose: Prompt Library core schema — catalog + JSONB parts + full-text search.
-- Module: apps.prompt-library.db
-- Public: schema plib (collection / category / prompt)

CREATE SCHEMA IF NOT EXISTS plib_meta;
CREATE SCHEMA IF NOT EXISTS plib;

CREATE TABLE IF NOT EXISTS plib_meta.schema_migrations (
    version     VARCHAR(64) PRIMARY KEY,
    description TEXT NOT NULL DEFAULT '',
    applied_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS plib.collection (
    id          TEXT PRIMARY KEY,
    title       TEXT NOT NULL,
    summary     TEXT NOT NULL DEFAULT '',
    sort_ord    INT NOT NULL DEFAULT 0,
    meta        JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);

COMMENT ON TABLE plib.collection IS 'Prompt museum top partition (e.g. agri_aiot)';

CREATE TABLE IF NOT EXISTS plib.category (
    id              TEXT PRIMARY KEY,
    collection_id   TEXT NOT NULL REFERENCES plib.collection (id) ON DELETE CASCADE,
    code            TEXT NOT NULL,
    title           TEXT NOT NULL,
    title_full      TEXT NOT NULL DEFAULT '',
    device_type     TEXT,
    window_label    TEXT NOT NULL DEFAULT '',
    batch_label     TEXT NOT NULL DEFAULT '',
    sort_ord        INT NOT NULL DEFAULT 0,
    source_path     TEXT NOT NULL DEFAULT '',
    meta            JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at      TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT uq_plib_category_collection_code UNIQUE (collection_id, code),
    CONSTRAINT uq_plib_category_device_type UNIQUE (device_type)
);

CREATE INDEX IF NOT EXISTS idx_plib_category_collection
    ON plib.category (collection_id, sort_ord);

COMMENT ON COLUMN plib.category.device_type IS
    'saas_ai_device_remarks device_type; unique when set';

CREATE TABLE IF NOT EXISTS plib.prompt (
    id              TEXT PRIMARY KEY,
    category_id     TEXT NOT NULL REFERENCES plib.category (id) ON DELETE CASCADE,
    slug            TEXT NOT NULL,
    title           TEXT NOT NULL,
    status          TEXT NOT NULL DEFAULT 'active'
        CHECK (status IN ('draft', 'active', 'archived')),
    version         INT NOT NULL DEFAULT 1,
    principle       TEXT NOT NULL DEFAULT '',
    system_text     TEXT NOT NULL DEFAULT '',
    body_md         TEXT NOT NULL DEFAULT '',
    -- Structured slices for API/UI without re-parsing md:
    -- { user_primary, user_vl, user_text_fallback, user_empty,
    --   slot_map:[{slot,source}], variables:[], sections:{} }
    parts           JSONB NOT NULL DEFAULT '{}'::jsonb,
    tags            TEXT[] NOT NULL DEFAULT '{}',
    source_path     TEXT NOT NULL DEFAULT '',
    content_sha256  TEXT NOT NULL DEFAULT '',
    search          TSVECTOR,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at      TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT uq_plib_prompt_category_slug_ver UNIQUE (category_id, slug, version)
);

CREATE INDEX IF NOT EXISTS idx_plib_prompt_category
    ON plib.prompt (category_id);
CREATE INDEX IF NOT EXISTS idx_plib_prompt_tags
    ON plib.prompt USING GIN (tags);
CREATE INDEX IF NOT EXISTS idx_plib_prompt_parts
    ON plib.prompt USING GIN (parts jsonb_path_ops);
CREATE INDEX IF NOT EXISTS idx_plib_prompt_search
    ON plib.prompt USING GIN (search);

COMMENT ON TABLE plib.prompt IS 'Versioned fill-frame prompt; body_md source + parts JSONB';

CREATE OR REPLACE FUNCTION plib.prompt_search_trigger()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    NEW.search :=
        setweight(to_tsvector('simple', coalesce(NEW.title, '')), 'A')
        || setweight(to_tsvector('simple', coalesce(NEW.system_text, '')), 'B')
        || setweight(to_tsvector('simple', coalesce(array_to_string(NEW.tags, ' '), '')), 'A')
        || setweight(to_tsvector('simple', coalesce(NEW.body_md, '')), 'C');
    NEW.updated_at := now();
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_plib_prompt_search ON plib.prompt;
CREATE TRIGGER trg_plib_prompt_search
    BEFORE INSERT OR UPDATE OF title, system_text, tags, body_md
    ON plib.prompt
    FOR EACH ROW
    EXECUTE PROCEDURE plib.prompt_search_trigger();
