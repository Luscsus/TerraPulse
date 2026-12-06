from collections.abc import Generator
from datetime import date, datetime, timedelta, timezone
from typing import Any

import psycopg
import pytest
from fastapi.testclient import TestClient

from app.db.session import get_db
from app.main import app
from app.services.telemetry import (
    DAILY_STREAK_COLUMNS,
    PLANT_STREAKS_DAILY_SQL,
    classify_health_status,
    evaluate_plant_streaks,
    get_plant_streaks,
)


class FakeCursor:
    """In-memory cursor stub capturing executed SQL and parameters."""

    def __init__(
        self,
        rows: list[Any],
        description: list[tuple[str]] | None = None,
    ) -> None:
        self.rows = rows
        self.description = description
        self.executed: list[tuple[str, tuple[Any, ...]]] = []

    def __enter__(self) -> "FakeCursor":
        return self

    def __exit__(self, exc_type: Any, exc: Any, tb: Any) -> None:
        return None

    def execute(self, query: str, params: tuple[Any, ...]) -> None:
        self.executed.append((query, params))

    def fetchall(self) -> list[Any]:
        return list(self.rows)


class FakeConnection:
    """In-memory connection stub returning a preconfigured FakeCursor."""

    def __init__(
        self,
        rows: list[Any],
        description: list[tuple[str]] | None = None,
    ) -> None:
        self.cursor_obj = FakeCursor(rows=rows, description=description)

    def cursor(self) -> FakeCursor:
        return self.cursor_obj


def _daily_row(
    day: date,
    *,
    plant_entity_id: str = "usr_9f8a_s01",
    species: str = "monstera deliciosa",
    total_samples: int = 24,
    ok_samples: int = 24,
    moisture_violation_samples: int = 0,
) -> dict[str, Any]:
    return {
        "day_bucket": datetime(day.year, day.month, day.day, tzinfo=timezone.utc),
        "plant_entity_id": plant_entity_id,
        "species": species,
        "total_samples": total_samples,
        "ok_samples": ok_samples,
        "moisture_violation_samples": moisture_violation_samples,
    }


@pytest.fixture
def client() -> Generator[TestClient, None, None]:
    yield TestClient(app)
    app.dependency_overrides.clear()


# ---------------------------------------------------------------------------
# Streak & health score domain logic unit tests
# ---------------------------------------------------------------------------


def test_consecutive_healthy_days_ending_today() -> None:
    ref = date(2026, 12, 6)
    rows = [
        _daily_row(date(2026, 12, 3), total_samples=24, ok_samples=24),
        _daily_row(date(2026, 12, 4), total_samples=24, ok_samples=23, moisture_violation_samples=1),
        _daily_row(date(2026, 12, 5), total_samples=24, ok_samples=22, moisture_violation_samples=2),
        _daily_row(date(2026, 12, 6), total_samples=12, ok_samples=12),
    ]

    summary = evaluate_plant_streaks("usr_9f8a_s01", rows, reference_date=ref)

    assert summary.plant_entity_id == "usr_9f8a_s01"
    assert summary.species == "monstera deliciosa"
    assert summary.current_streak == 4
    assert summary.longest_streak == 4
    assert summary.healthy_days == 4
    assert summary.total_days_evaluated == 4
    assert summary.health_score_percent == 96
    assert summary.health_status == "optimal"
    assert summary.last_evaluated_date == date(2026, 12, 6)
    assert all(day.is_healthy for day in summary.daily_breakdown)


def test_streak_stays_active_when_yesterday_was_healthy_and_today_not_yet_aggregated() -> None:
    ref = date(2026, 12, 6)
    rows = [
        _daily_row(date(2026, 12, 3)),
        _daily_row(date(2026, 12, 4)),
        _daily_row(date(2026, 12, 5)),
    ]

    summary = evaluate_plant_streaks("usr_9f8a_s01", rows, reference_date=ref)

    assert summary.current_streak == 3
    assert summary.longest_streak == 3


def test_streak_expires_when_latest_healthy_day_is_older_than_yesterday() -> None:
    ref = date(2026, 12, 6)
    rows = [
        _daily_row(date(2026, 12, 1)),
        _daily_row(date(2026, 12, 2)),
        _daily_row(date(2026, 12, 3)),
    ]

    summary = evaluate_plant_streaks("usr_9f8a_s01", rows, reference_date=ref)

    assert summary.current_streak == 0
    assert summary.longest_streak == 3
    assert summary.healthy_days == 3


def test_calendar_gap_and_unhealthy_day_reset_streak() -> None:
    ref = date(2026, 12, 10)
    rows = [
        # 4-day healthy run (Dec 1-4)
        _daily_row(date(2026, 12, 1)),
        _daily_row(date(2026, 12, 2)),
        _daily_row(date(2026, 12, 3)),
        _daily_row(date(2026, 12, 4)),
        # Dec 5 missing (gap breaks streak)
        _daily_row(date(2026, 12, 6)),
        # Dec 7 unhealthy (18/24 = 75% < 90%)
        _daily_row(date(2026, 12, 7), total_samples=24, ok_samples=18, moisture_violation_samples=6),
        # 3-day active run (Dec 8-10)
        _daily_row(date(2026, 12, 8)),
        _daily_row(date(2026, 12, 9)),
        _daily_row(date(2026, 12, 10)),
    ]

    summary = evaluate_plant_streaks("usr_9f8a_s01", rows, reference_date=ref)

    assert summary.longest_streak == 4
    assert summary.current_streak == 3
    assert summary.healthy_days == 8
    assert summary.total_days_evaluated == 9
    dec7 = next(d for d in summary.daily_breakdown if d.day == date(2026, 12, 7))
    assert dec7.is_healthy is False
    assert dec7.health_score_percent == 75


def test_exact_90_percent_boundary_and_moisture_violation_guard() -> None:
    ref = date(2026, 12, 6)
    rows = [
        # Exact 90% ok with 10% moisture violation -> healthy
        _daily_row(date(2026, 12, 5), total_samples=10, ok_samples=9, moisture_violation_samples=1),
        # Sensor reported ok_samples=24 despite 6 moisture violations -> unhealthy (75%)
        _daily_row(date(2026, 12, 6), total_samples=24, ok_samples=24, moisture_violation_samples=6),
    ]

    summary = evaluate_plant_streaks("usr_9f8a_s01", rows, reference_date=ref)

    assert summary.daily_breakdown[0].is_healthy is True
    assert summary.daily_breakdown[0].health_score_percent == 90
    assert summary.daily_breakdown[1].is_healthy is False
    assert summary.daily_breakdown[1].health_score_percent == 75
    assert summary.current_streak == 0
    assert summary.longest_streak == 1


def test_health_status_classification_tiers() -> None:
    assert classify_health_status(0, has_data=False) == "unknown"
    assert classify_health_status(95, has_data=True) == "optimal"
    assert classify_health_status(90, has_data=True) == "optimal"
    assert classify_health_status(89, has_data=True) == "good"
    assert classify_health_status(70, has_data=True) == "good"
    assert classify_health_status(69, has_data=True) == "attention"
    assert classify_health_status(50, has_data=True) == "attention"
    assert classify_health_status(49, has_data=True) == "critical"


def test_service_queries_daily_aggregate_and_handles_tuple_rows() -> None:
    ref = date(2026, 12, 6)
    tuple_rows = [
        (
            datetime(2026, 12, 5, 0, 0, tzinfo=timezone.utc),
            "usr_tuple_01",
            "epipremnum aureum",
            24,
            24,
            0,
        ),
        (
            datetime(2026, 12, 6, 0, 0, tzinfo=timezone.utc),
            "usr_tuple_01",
            "epipremnum aureum",
            24,
            23,
            1,
        ),
    ]
    description = [(col,) for col in DAILY_STREAK_COLUMNS]
    conn = FakeConnection(rows=tuple_rows, description=description)

    summary = get_plant_streaks(conn, "usr_tuple_01", days=60, reference_date=ref)

    assert summary.current_streak == 2
    assert summary.longest_streak == 2
    assert summary.species == "epipremnum aureum"
    assert summary.health_status == "optimal"

    query, params = conn.cursor_obj.executed[0]
    assert query == PLANT_STREAKS_DAILY_SQL
    assert "FROM plant_metrics_daily" in query
    assert "ORDER BY day_bucket ASC" in query
    assert params == ("usr_tuple_01", 60)


def test_service_blank_id_skips_db_query() -> None:
    conn = FakeConnection(rows=[])

    summary = get_plant_streaks(conn, "   ")

    assert summary.current_streak == 0
    assert summary.health_status == "unknown"
    assert conn.cursor_obj.executed == []


# ---------------------------------------------------------------------------
# HTTP endpoint unit tests (GET /plants/{plant_entity_id}/streaks)
# ---------------------------------------------------------------------------


def test_get_streaks_endpoint_returns_summary(client: TestClient) -> None:
    today = datetime.now(timezone.utc).date()
    rows = [
        _daily_row(today - timedelta(days=2), total_samples=24, ok_samples=24),
        _daily_row(today - timedelta(days=1), total_samples=24, ok_samples=23, moisture_violation_samples=1),
        _daily_row(today, total_samples=12, ok_samples=12),
    ]
    conn = FakeConnection(rows=rows)
    app.dependency_overrides[get_db] = lambda: conn

    response = client.get("/plants/usr_9f8a_s01/streaks")

    assert response.status_code == 200
    payload = response.json()
    assert payload["plant_entity_id"] == "usr_9f8a_s01"
    assert payload["species"] == "monstera deliciosa"
    assert payload["current_streak"] == 3
    assert payload["longest_streak"] == 3
    assert payload["health_score_percent"] == 98
    assert payload["health_status"] == "optimal"
    assert payload["healthy_days"] == 3
    assert payload["total_days_evaluated"] == 3
    assert len(payload["daily_breakdown"]) == 3

    assert conn.cursor_obj.executed[0] == (
        PLANT_STREAKS_DAILY_SQL,
        ("usr_9f8a_s01", 90),
    )


def test_get_streaks_endpoint_custom_days_and_empty_plant(client: TestClient) -> None:
    conn = FakeConnection(rows=[])
    app.dependency_overrides[get_db] = lambda: conn

    response = client.get("/plants/%20new_plant%20/streaks?days=30")

    assert response.status_code == 200
    payload = response.json()
    assert payload["plant_entity_id"] == "new_plant"
    assert payload["current_streak"] == 0
    assert payload["longest_streak"] == 0
    assert payload["health_score_percent"] == 0
    assert payload["health_status"] == "unknown"
    assert payload["last_evaluated_date"] is None
    assert payload["daily_breakdown"] == []

    assert conn.cursor_obj.executed[0] == (
        PLANT_STREAKS_DAILY_SQL,
        ("new_plant", 30),
    )


def test_get_streaks_endpoint_validation_errors(client: TestClient) -> None:
    conn = FakeConnection(rows=[])
    app.dependency_overrides[get_db] = lambda: conn

    assert client.get("/plants/usr_9f8a_s01/streaks?days=0").status_code == 422
    assert client.get("/plants/usr_9f8a_s01/streaks?days=366").status_code == 422
    assert client.get("/plants/%20/streaks").status_code == 422
    assert conn.cursor_obj.executed == []


def test_get_streaks_endpoint_returns_503_when_db_unavailable(
    client: TestClient,
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    def _raise_connect_error(*args: Any, **kwargs: Any) -> Any:
        raise psycopg.OperationalError("connection refused")

    monkeypatch.setattr(psycopg, "connect", _raise_connect_error)

    response = client.get("/plants/usr_9f8a_s01/streaks")

    assert response.status_code == 503
    assert response.json()["detail"] == "Database connection unavailable."
