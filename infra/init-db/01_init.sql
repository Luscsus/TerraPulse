-- TerraPulse TimescaleDB Schema Initialization
-- Matches the shared data contract in dokumentacija/04_podatkovni_model_in_arhitektura.md

CREATE EXTENSION IF NOT EXISTS timescaledb;

CREATE TABLE IF NOT EXISTS plant_metrics (
    time TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    plant_entity_id TEXT NOT NULL,
    species TEXT,
    plant_state TEXT,
    soil_moisture DOUBLE PRECISION,
    temperature DOUBLE PRECISION,
    air_humidity DOUBLE PRECISION,
    illuminance DOUBLE PRECISION,
    dli DOUBLE PRECISION,
    vapour_pressure_deficit DOUBLE PRECISION,
    moisture_status TEXT,
    temperature_status TEXT,
    illuminance_status TEXT,
    humidity_status TEXT,
    dli_status TEXT,
    vpd_status TEXT,
    battery DOUBLE PRECISION
);

SELECT create_hypertable(
    'plant_metrics',
    by_range('time', INTERVAL '7 days'),
    if_not_exists => TRUE
);

CREATE INDEX IF NOT EXISTS idx_plant_metrics_entity_time
    ON plant_metrics (plant_entity_id, time DESC);

-- Hourly Continuous Aggregate (for 24h & 7d charts)
CREATE MATERIALIZED VIEW IF NOT EXISTS plant_metrics_hourly
WITH (timescaledb.continuous) AS
SELECT
    time_bucket('1 hour', time) AS bucket,
    plant_entity_id,
    LAST(species, time) AS species,
    AVG(soil_moisture) AS avg_soil_moisture,
    MIN(soil_moisture) AS min_soil_moisture,
    MAX(soil_moisture) AS max_soil_moisture,
    AVG(temperature) AS avg_temperature,
    MIN(temperature) AS min_temperature,
    MAX(temperature) AS max_temperature,
    AVG(air_humidity) AS avg_air_humidity,
    AVG(illuminance) AS avg_illuminance,
    MAX(dli) AS max_dli,
    AVG(vapour_pressure_deficit) AS avg_vpd,
    LAST(battery, time) AS last_battery,
    COUNT(*) AS total_samples,
    COUNT(*) FILTER (WHERE plant_state = 'ok') AS ok_samples,
    COUNT(*) FILTER (WHERE moisture_status = 'low') AS low_moisture_samples
FROM plant_metrics
GROUP BY bucket, plant_entity_id
WITH NO DATA;

SELECT add_continuous_aggregate_policy(
    'plant_metrics_hourly',
    start_offset => INTERVAL '3 hours',
    end_offset => INTERVAL '5 minutes',
    schedule_interval => INTERVAL '15 minutes',
    if_not_exists => TRUE
);

-- Daily Continuous Aggregate (for 30d charts & Daily Health Streaks)
CREATE MATERIALIZED VIEW IF NOT EXISTS plant_metrics_daily
WITH (timescaledb.continuous) AS
SELECT
    time_bucket('1 day', time) AS day_bucket,
    plant_entity_id,
    LAST(species, time) AS species,
    AVG(soil_moisture) AS avg_soil_moisture,
    MIN(soil_moisture) AS min_soil_moisture,
    MAX(soil_moisture) AS max_soil_moisture,
    AVG(temperature) AS avg_temperature,
    MIN(temperature) AS min_temperature,
    MAX(temperature) AS max_temperature,
    AVG(air_humidity) AS avg_air_humidity,
    AVG(illuminance) AS avg_illuminance,
    MAX(dli) AS daily_dli,
    AVG(vapour_pressure_deficit) AS avg_vpd,
    MIN(battery) AS min_battery,
    COUNT(*) AS total_samples,
    COUNT(*) FILTER (WHERE plant_state = 'ok') AS ok_samples,
    COUNT(*) FILTER (WHERE moisture_status != 'ok') AS moisture_violation_samples
FROM plant_metrics
GROUP BY day_bucket, plant_entity_id
WITH NO DATA;

SELECT add_continuous_aggregate_policy(
    'plant_metrics_daily',
    start_offset => INTERVAL '3 days',
    end_offset => INTERVAL '1 hour',
    schedule_interval => INTERVAL '1 hour',
    if_not_exists => TRUE
);

-- Compression & Retention Policies
ALTER TABLE plant_metrics SET (
    timescaledb.compress,
    timescaledb.compress_segmentby = 'plant_entity_id',
    timescaledb.compress_orderby = 'time DESC'
);

SELECT add_compression_policy('plant_metrics', INTERVAL '7 days', if_not_exists => TRUE);

ALTER MATERIALIZED VIEW plant_metrics_hourly SET (
    timescaledb.compress = true
);

SELECT add_compression_policy('plant_metrics_hourly', INTERVAL '30 days', if_not_exists => TRUE);

SELECT add_retention_policy('plant_metrics', INTERVAL '90 days', if_not_exists => TRUE);
SELECT add_retention_policy('plant_metrics_hourly', INTERVAL '365 days', if_not_exists => TRUE);
