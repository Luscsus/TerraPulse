from collections.abc import Mapping, Sequence
from typing import Any

from app.schemas.plant import HistoryPoint, HistoryRange, LatestMetric

LATEST_METRIC_COLUMNS: tuple[str, ...] = (
    "plant_entity_id",
    "time",
    "species",
    "plant_state",
    "soil_moisture",
    "temperature",
    "air_humidity",
    "illuminance",
    "dli",
    "vapour_pressure_deficit",
    "moisture_status",
    "temperature_status",
    "illuminance_status",
    "humidity_status",
    "dli_status",
    "vpd_status",
    "battery",
)

HISTORY_POINT_COLUMNS: tuple[str, ...] = (
    "bucket",
    "plant_entity_id",
    "species",
    "avg_soil_moisture",
    "min_soil_moisture",
    "max_soil_moisture",
    "avg_temperature",
    "min_temperature",
    "max_temperature",
    "avg_air_humidity",
    "avg_illuminance",
    "dli",
    "avg_vpd",
    "battery",
    "total_samples",
    "ok_samples",
)

LATEST_PLANTS_WITH_WINDOW_SQL = """
SELECT DISTINCT ON (plant_entity_id)
    plant_entity_id,
    time,
    species,
    plant_state,
    soil_moisture,
    temperature,
    air_humidity,
    illuminance,
    dli,
    vapour_pressure_deficit,
    moisture_status,
    temperature_status,
    illuminance_status,
    humidity_status,
    dli_status,
    vpd_status,
    battery
FROM plant_metrics
WHERE plant_entity_id = ANY(%s)
  AND time > NOW() - make_interval(hours => %s)
ORDER BY plant_entity_id, time DESC;
"""

LATEST_PLANTS_SQL = """
SELECT DISTINCT ON (plant_entity_id)
    plant_entity_id,
    time,
    species,
    plant_state,
    soil_moisture,
    temperature,
    air_humidity,
    illuminance,
    dli,
    vapour_pressure_deficit,
    moisture_status,
    temperature_status,
    illuminance_status,
    humidity_status,
    dli_status,
    vpd_status,
    battery
FROM plant_metrics
WHERE plant_entity_id = ANY(%s)
ORDER BY plant_entity_id, time DESC;
"""

PLANT_HISTORY_HOURLY_SQL = """
SELECT
    bucket,
    plant_entity_id,
    species,
    avg_soil_moisture,
    min_soil_moisture,
    max_soil_moisture,
    avg_temperature,
    min_temperature,
    max_temperature,
    avg_air_humidity,
    avg_illuminance,
    max_dli AS dli,
    avg_vpd,
    last_battery AS battery,
    total_samples,
    ok_samples
FROM plant_metrics_hourly
WHERE plant_entity_id = %s
  AND bucket >= NOW() - make_interval(hours => %s)
ORDER BY bucket ASC;
"""

PLANT_HISTORY_DAILY_SQL = """
SELECT
    day_bucket AS bucket,
    plant_entity_id,
    species,
    avg_soil_moisture,
    min_soil_moisture,
    max_soil_moisture,
    avg_temperature,
    min_temperature,
    max_temperature,
    avg_air_humidity,
    avg_illuminance,
    daily_dli AS dli,
    avg_vpd,
    min_battery AS battery,
    total_samples,
    ok_samples
FROM plant_metrics_daily
WHERE plant_entity_id = %s
  AND day_bucket >= NOW() - make_interval(days => %s)
ORDER BY day_bucket ASC;
"""


def _row_to_model(
    row: Any,
    model_cls: type[LatestMetric] | type[HistoryPoint],
    fallback_columns: tuple[str, ...],
    cursor_description: Any = None,
) -> Any:
    """Convert a dict or sequence database row into a Pydantic model."""
    if isinstance(row, Mapping):
        return model_cls.model_validate(row)

    if cursor_description:
        columns = [col[0] for col in cursor_description]
    else:
        columns = list(fallback_columns)
    return model_cls.model_validate(dict(zip(columns, row, strict=False)))


def get_latest_plant_metrics(
    conn: Any,
    plant_ids: Sequence[str],
    *,
    max_age_hours: int | None = 24,
) -> list[LatestMetric]:
    """Fetch the latest telemetry reading per plant using DISTINCT ON.

    Uses the composite index ``(plant_entity_id, time DESC)`` on ``plant_metrics``
    and, when ``max_age_hours`` is set (default 24h), restricts the scan window
    so TimescaleDB prunes older chunks.
    """
    entity_ids = list(plant_ids)
    if not entity_ids:
        return []

    if max_age_hours is not None:
        query = LATEST_PLANTS_WITH_WINDOW_SQL
        params: tuple[Any, ...] = (entity_ids, max_age_hours)
    else:
        query = LATEST_PLANTS_SQL
        params = (entity_ids,)

    with conn.cursor() as cur:
        cur.execute(query, params)
        rows = cur.fetchall()
        description = getattr(cur, "description", None)

    return [
        _row_to_model(row, LatestMetric, LATEST_METRIC_COLUMNS, description)
        for row in rows
    ]


def get_plant_history(
    conn: Any,
    plant_entity_id: str,
    *,
    history_range: HistoryRange = HistoryRange.HOURS_24,
) -> list[HistoryPoint]:
    """Fetch aggregated time-series history for a plant from continuous aggregates.

    - ``24h`` / ``7d``: reads ``plant_metrics_hourly`` (last 24 or 168 hours)
    - ``30d``: reads ``plant_metrics_daily`` (last 30 days)
    """
    entity_id = plant_entity_id.strip()
    if not entity_id:
        return []

    if history_range == HistoryRange.HOURS_24:
        query = PLANT_HISTORY_HOURLY_SQL
        params: tuple[Any, ...] = (entity_id, 24)
    elif history_range == HistoryRange.DAYS_7:
        query = PLANT_HISTORY_HOURLY_SQL
        params = (entity_id, 7 * 24)
    elif history_range == HistoryRange.DAYS_30:
        query = PLANT_HISTORY_DAILY_SQL
        params = (entity_id, 30)
    else:  # pragma: no cover - defensive guard for non-Enum callers
        raise ValueError(f"Unsupported history range: {history_range!r}")

    with conn.cursor() as cur:
        cur.execute(query, params)
        rows = cur.fetchall()
        description = getattr(cur, "description", None)

    return [
        _row_to_model(row, HistoryPoint, HISTORY_POINT_COLUMNS, description)
        for row in rows
    ]
