from collections.abc import Mapping, Sequence
from typing import Any

from app.schemas.plant import LatestMetric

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


def _row_to_latest_metric(row: Any, cursor_description: Any = None) -> LatestMetric:
    """Convert a dict or sequence database row into a LatestMetric model."""
    if isinstance(row, Mapping):
        return LatestMetric.model_validate(row)

    if cursor_description:
        columns = [col[0] for col in cursor_description]
    else:
        columns = list(LATEST_METRIC_COLUMNS)
    return LatestMetric.model_validate(dict(zip(columns, row, strict=False)))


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

    return [_row_to_latest_metric(row, description) for row in rows]
