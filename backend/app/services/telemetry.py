from collections.abc import Mapping, Sequence
from datetime import date, datetime, timezone
from typing import Any

from app.schemas.plant import (
    DailyHealthStatus,
    HistoryPoint,
    HistoryRange,
    LatestMetric,
    StreakSummary,
)

HEALTHY_DAY_RATIO_THRESHOLD = 0.90
MAX_MOISTURE_VIOLATION_RATIO = 0.10
RECENT_HEALTH_WINDOW_DAYS = 7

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

DAILY_STREAK_COLUMNS: tuple[str, ...] = (
    "day_bucket",
    "plant_entity_id",
    "species",
    "total_samples",
    "ok_samples",
    "moisture_violation_samples",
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

PLANT_STREAKS_DAILY_SQL = """
SELECT
    day_bucket,
    plant_entity_id,
    species,
    total_samples,
    ok_samples,
    moisture_violation_samples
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


def _row_to_dict(
    row: Any,
    fallback_columns: tuple[str, ...],
    cursor_description: Any = None,
) -> dict[str, Any]:
    if isinstance(row, Mapping):
        return dict(row)
    if cursor_description:
        columns = [col[0] for col in cursor_description]
    else:
        columns = list(fallback_columns)
    return dict(zip(columns, row, strict=False))


def _to_utc_date(value: datetime | date) -> date:
    if isinstance(value, datetime):
        if value.tzinfo is not None:
            return value.astimezone(timezone.utc).date()
        return value.date()
    return value


def classify_health_status(health_score_percent: int, *, has_data: bool) -> str:
    """Map numeric 0-100 health score to a categorical plant health status."""
    if not has_data:
        return "unknown"
    if health_score_percent >= 90:
        return "optimal"
    if health_score_percent >= 70:
        return "good"
    if health_score_percent >= 50:
        return "attention"
    return "critical"


def evaluate_plant_streaks(
    plant_entity_id: str,
    daily_rows: Sequence[Mapping[str, Any]],
    *,
    reference_date: date | None = None,
    healthy_ratio_threshold: float = HEALTHY_DAY_RATIO_THRESHOLD,
    max_moisture_violation_ratio: float = MAX_MOISTURE_VIOLATION_RATIO,
    health_window_days: int = RECENT_HEALTH_WINDOW_DAYS,
) -> StreakSummary:
    """Compute consecutive healthy-day streaks and overall health score.

    A day qualifies as healthy when ``total_samples > 0``, the effective share
    of ``ok`` samples is at least ``healthy_ratio_threshold`` (default 90%),
    and moisture violations do not exceed ``max_moisture_violation_ratio``
    (default 10%). Calendar gaps or unhealthy days reset the streak.
    """
    ref_date = reference_date or datetime.now(timezone.utc).date()
    sorted_rows = sorted(
        daily_rows,
        key=lambda r: _to_utc_date(r["day_bucket"]),
    )

    breakdown: list[DailyHealthStatus] = []
    effective_ok_per_day: list[tuple[int, int]] = []
    species: str | None = None

    running_streak = 0
    longest_streak = 0
    prev_day: date | None = None
    prev_healthy = False

    for row in sorted_rows:
        day = _to_utc_date(row["day_bucket"])
        if row.get("species"):
            species = str(row["species"])

        total = max(0, int(row.get("total_samples") or 0))
        ok = max(0, min(total, int(row.get("ok_samples") or 0)))
        moisture_violations = max(
            0, min(total, int(row.get("moisture_violation_samples") or 0))
        )

        # Guard against double-counting while still penalizing moisture violations
        # if a custom sensor reported plant_state='ok' despite moisture violations.
        effective_ok = min(ok, max(0, total - moisture_violations))
        ok_ratio = effective_ok / total if total > 0 else 0.0
        violation_ratio = moisture_violations / total if total > 0 else 1.0

        day_score = max(0, min(100, round(ok_ratio * 100)))
        is_healthy = (
            total > 0
            and ok_ratio >= healthy_ratio_threshold
            and violation_ratio <= max_moisture_violation_ratio
        )

        breakdown.append(
            DailyHealthStatus(
                day=day,
                total_samples=total,
                ok_samples=ok,
                moisture_violation_samples=moisture_violations,
                health_score_percent=day_score,
                is_healthy=is_healthy,
            )
        )
        effective_ok_per_day.append((effective_ok, total))

        if is_healthy:
            if prev_day is not None and (day - prev_day).days == 1 and prev_healthy:
                running_streak += 1
            else:
                running_streak = 1
            if running_streak > longest_streak:
                longest_streak = running_streak
        else:
            running_streak = 0

        prev_day = day
        prev_healthy = is_healthy

    if breakdown and breakdown[-1].is_healthy and (ref_date - breakdown[-1].day).days <= 1:
        current_streak = running_streak
    else:
        current_streak = 0

    recent_slice = effective_ok_per_day[-health_window_days:]
    recent_effective_ok = sum(ok_cnt for ok_cnt, _ in recent_slice)
    recent_total = sum(tot_cnt for _, tot_cnt in recent_slice)
    health_score_percent = (
        max(0, min(100, round((recent_effective_ok / recent_total) * 100)))
        if recent_total > 0
        else 0
    )

    return StreakSummary(
        plant_entity_id=plant_entity_id,
        species=species,
        current_streak=current_streak,
        longest_streak=longest_streak,
        health_score_percent=health_score_percent,
        health_status=classify_health_status(
            health_score_percent,
            has_data=recent_total > 0,
        ),
        healthy_days=sum(1 for d in breakdown if d.is_healthy),
        total_days_evaluated=len(breakdown),
        last_evaluated_date=breakdown[-1].day if breakdown else None,
        daily_breakdown=breakdown,
    )


def get_plant_streaks(
    conn: Any,
    plant_entity_id: str,
    *,
    days: int = 90,
    reference_date: date | None = None,
) -> StreakSummary:
    """Query plant_metrics_daily and compute health streak & score for a plant."""
    entity_id = plant_entity_id.strip()
    if not entity_id:
        return evaluate_plant_streaks(entity_id, [], reference_date=reference_date)

    with conn.cursor() as cur:
        cur.execute(PLANT_STREAKS_DAILY_SQL, (entity_id, days))
        rows = cur.fetchall()
        description = getattr(cur, "description", None)

    normalized_rows = [
        _row_to_dict(row, DAILY_STREAK_COLUMNS, description) for row in rows
    ]
    return evaluate_plant_streaks(
        entity_id,
        normalized_rows,
        reference_date=reference_date,
    )
