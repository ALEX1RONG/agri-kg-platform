-- Purpose: mock TSDB latest metrics + plot context view.
-- Module: apps.agri_kg.db.migrations
-- Public: mock_tsdb.plot_latest_metrics, mock_tsdb.v_plot_context

CREATE TABLE IF NOT EXISTS mock_tsdb.plot_latest_metrics (
    plot_id            VARCHAR(32) PRIMARY KEY REFERENCES ods.plot (plot_id),
    soil_moisture      REAL NOT NULL,
    soil_temp          REAL,
    soil_ec            REAL,
    rain_mm_24h        REAL NOT NULL DEFAULT 0,
    rain_days_forecast INT NOT NULL DEFAULT 0,
    observed_at        TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE OR REPLACE VIEW mock_tsdb.v_plot_context AS
SELECT
    p.plot_id,
    p.plot_name,
    p.soil_texture,
    p.irrigation_type,
    cis.crop_id,
    cis.crop_instance_id,
    cis.sow_date,
    cis.current_stage,
    m.soil_moisture,
    m.soil_temp,
    m.soil_ec,
    m.rain_mm_24h,
    m.rain_days_forecast,
    m.observed_at
FROM ods.plot p
JOIN dws.crop_instance_state cis ON cis.plot_id = p.plot_id
LEFT JOIN mock_tsdb.plot_latest_metrics m ON m.plot_id = p.plot_id;

COMMENT ON TABLE mock_tsdb.plot_latest_metrics IS 'Demo sensor snapshot; replace with real TSDB in production';
COMMENT ON VIEW mock_tsdb.v_plot_context IS 'Convenience join: plot + active crop instance + latest metrics';
