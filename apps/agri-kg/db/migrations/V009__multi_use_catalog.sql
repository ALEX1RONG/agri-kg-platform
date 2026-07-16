-- Purpose: allow multiple corn uses to share the grain moisture standard table.
-- Module: apps.agri_kg.db.migrations
-- Public: loosened dws.standard_catalog.table_name check

ALTER TABLE dws.standard_catalog
    DROP CONSTRAINT IF EXISTS standard_catalog_table_name_check;

ALTER TABLE dws.standard_catalog
    ADD CONSTRAINT standard_catalog_table_name_check
    CHECK (table_name IN ('std_corn_grain_moisture'));

COMMENT ON CONSTRAINT standard_catalog_table_name_check ON dws.standard_catalog IS
    'MVP: 籽粒/青贮/鲜食均可挂到 std_corn_grain_moisture；后续再拆独立标准表';
