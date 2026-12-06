from typing import Annotated, Any

from fastapi import APIRouter, Depends, HTTPException, Path, Query, status

from app.db.session import get_db
from app.schemas.plant import HistoryPoint, HistoryRange, LatestMetric, StreakSummary
from app.services.telemetry import (
    get_latest_plant_metrics,
    get_plant_history,
    get_plant_streaks,
)

MAX_PLANT_IDS = 200

router = APIRouter(prefix="/plants", tags=["Plants"])


def parse_plant_ids(raw_plant_ids: list[str]) -> list[str]:
    """Normalize comma-separated and repeated plant_ids into a unique ordered list."""
    parsed: list[str] = []
    seen: set[str] = set()

    for raw in raw_plant_ids:
        for item in raw.split(","):
            entity_id = item.strip()
            if entity_id and entity_id not in seen:
                seen.add(entity_id)
                parsed.append(entity_id)

    if not parsed:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="At least one non-empty plant_entity_id must be provided in plant_ids.",
        )

    if len(parsed) > MAX_PLANT_IDS:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail=f"At most {MAX_PLANT_IDS} plant_ids may be requested at once.",
        )

    return parsed


def get_validated_plant_ids(
    plant_ids: Annotated[
        list[str],
        Query(
            description=(
                "Comma-separated or repeated plant_entity_id values "
                "(e.g. plant_ids=usr_9f8a_s01,zlati_potos)."
            ),
        ),
    ],
) -> list[str]:
    """Validate and normalize the plant_ids query parameter before acquiring a DB connection."""
    return parse_plant_ids(plant_ids)


@router.get(
    "/latest",
    response_model=list[LatestMetric],
    summary="Get latest telemetry and status for requested plants",
)
def list_latest_plant_metrics(
    plant_ids: Annotated[list[str], Depends(get_validated_plant_ids)],
    max_age_hours: Annotated[
        int,
        Query(
            ge=1,
            le=2160,
            description=(
                "Only consider readings newer than this many hours "
                "(default: 24h for TimescaleDB chunk pruning)."
            ),
        ),
    ] = 24,
    include_stale: Annotated[
        bool,
        Query(
            description=(
                "When true, ignores max_age_hours and returns the latest reading "
                "regardless of age."
            ),
        ),
    ] = False,
    conn: Any = Depends(get_db),
) -> list[LatestMetric]:
    """Return the most recent metric snapshot for each requested plant."""
    effective_max_age = None if include_stale else max_age_hours
    return get_latest_plant_metrics(
        conn,
        plant_ids,
        max_age_hours=effective_max_age,
    )


def get_validated_plant_entity_id(
    plant_entity_id: Annotated[
        str,
        Path(
            description="Unique plant/sensor identifier (e.g. usr_9f8a_s01).",
        ),
    ],
) -> str:
    """Validate and trim the plant_entity_id path parameter."""
    cleaned = plant_entity_id.strip()
    if not cleaned:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="plant_entity_id must not be empty.",
        )
    return cleaned


@router.get(
    "/{plant_entity_id}/history",
    response_model=list[HistoryPoint],
    summary="Get aggregated historical telemetry for a plant",
)
def get_plant_history_metrics(
    plant_entity_id: Annotated[str, Depends(get_validated_plant_entity_id)],
    time_range: Annotated[
        HistoryRange,
        Query(
            alias="range",
            description="Time range for history chart: 24h, 7d (hourly aggregate), or 30d (daily aggregate).",
        ),
    ] = HistoryRange.HOURS_24,
    conn: Any = Depends(get_db),
) -> list[HistoryPoint]:
    """Return chronological aggregated metrics for 24h, 7d, or 30d plant charts."""
    return get_plant_history(
        conn,
        plant_entity_id,
        history_range=time_range,
    )


@router.get(
    "/{plant_entity_id}/streaks",
    response_model=StreakSummary,
    summary="Get daily health streak and overall health score for a plant",
)
def get_plant_streak_summary(
    plant_entity_id: Annotated[str, Depends(get_validated_plant_entity_id)],
    days: Annotated[
        int,
        Query(
            ge=1,
            le=365,
            description="Number of past days from plant_metrics_daily to evaluate (default: 90).",
        ),
    ] = 90,
    conn: Any = Depends(get_db),
) -> StreakSummary:
    """Compute consecutive healthy days and overall health score from plant_metrics_daily."""
    return get_plant_streaks(
        conn,
        plant_entity_id,
        days=days,
    )
