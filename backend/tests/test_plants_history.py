from collections.abc import Generator
from datetime import datetime, timezone
from typing import Any

import psycopg
import pytest
from fastapi.testclient import TestClient

from app.db.session import get_db
from app.main import app
from app.schemas.plant import HistoryRange
from app.services.telemetry import (
    HISTORY_POINT_COLUMNS,
    PLANT_HISTORY_DAILY_SQL,
    PLANT_HISTORY_HOURLY_SQL,
    get_plant_history,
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


def _sample_history_row(
    bucket: datetime | None = None,
    plant_entity_id: str = "usr_9f8a_s01",
    species: str = "monstera deliciosa",
    avg_soil_moisture: float = 53.4,
    dli: float = 6.2,
    battery: float = 94.0,
    total_samples: int = 1,
    ok_samples: int = 1,
) -> dict[str, Any]:
    return {
        "bucket": bucket or datetime(2026, 12, 6, 11, 0, tzinfo=timezone.utc),
        "plant_entity_id": plant_entity_id,
        "species": species,
        "avg_soil_moisture": avg_soil_moisture,
        "min_soil_moisture": avg_soil_moisture - 1.2,
        "max_soil_moisture": avg_soil_moisture + 1.0,
        "avg_temperature": 22.6,
        "min_temperature": 21.8,
        "max_temperature": 23.4,
        "avg_air_humidity": 57.5,
        "avg_illuminance": 1420.0,
        "dli": dli,
        "avg_vpd": 0.94,
        "battery": battery,
        "total_samples": total_samples,
        "ok_samples": ok_samples,
    }


@pytest.fixture
def client() -> Generator[TestClient, None, None]:
    yield TestClient(app)
    app.dependency_overrides.clear()


# ---------------------------------------------------------------------------
# Service layer unit tests (plant_metrics_hourly vs plant_metrics_daily)
# ---------------------------------------------------------------------------


def test_service_24h_reads_hourly_continuous_aggregate() -> None:
    rows = [
        _sample_history_row(datetime(2026, 12, 6, 10, 0, tzinfo=timezone.utc)),
        _sample_history_row(datetime(2026, 12, 6, 11, 0, tzinfo=timezone.utc)),
    ]
    conn = FakeConnection(rows=rows)

    result = get_plant_history(conn, "usr_9f8a_s01", history_range=HistoryRange.HOURS_24)

    assert len(result) == 2
    assert result[0].bucket < result[1].bucket
    assert result[0].dli == 6.2
    assert result[0].battery == 94.0

    query, params = conn.cursor_obj.executed[0]
    assert query == PLANT_HISTORY_HOURLY_SQL
    assert "FROM plant_metrics_hourly" in query
    assert "ORDER BY bucket ASC" in query
    assert params == ("usr_9f8a_s01", 24)


def test_service_7d_reads_hourly_continuous_aggregate_for_168_hours() -> None:
    conn = FakeConnection(rows=[_sample_history_row()])

    result = get_plant_history(conn, "usr_9f8a_s01", history_range=HistoryRange.DAYS_7)

    assert len(result) == 1
    query, params = conn.cursor_obj.executed[0]
    assert query == PLANT_HISTORY_HOURLY_SQL
    assert "FROM plant_metrics_hourly" in query
    assert params == ("usr_9f8a_s01", 168)


def test_service_30d_reads_daily_continuous_aggregate() -> None:
    rows = [
        _sample_history_row(
            bucket=datetime(2026, 11, 10, 0, 0, tzinfo=timezone.utc),
            dli=7.8,
            battery=91.0,
            total_samples=24,
            ok_samples=23,
        )
    ]
    conn = FakeConnection(rows=rows)

    result = get_plant_history(conn, "usr_9f8a_s01", history_range=HistoryRange.DAYS_30)

    assert len(result) == 1
    assert result[0].total_samples == 24
    assert result[0].ok_samples == 23
    assert result[0].dli == 7.8
    assert result[0].battery == 91.0

    query, params = conn.cursor_obj.executed[0]
    assert query == PLANT_HISTORY_DAILY_SQL
    assert "FROM plant_metrics_daily" in query
    assert "day_bucket AS bucket" in query
    assert "daily_dli AS dli" in query
    assert "min_battery AS battery" in query
    assert "ORDER BY day_bucket ASC" in query
    assert params == ("usr_9f8a_s01", 30)


def test_service_handles_blank_id_without_db_query() -> None:
    conn = FakeConnection(rows=[])

    result = get_plant_history(conn, "   ", history_range=HistoryRange.HOURS_24)

    assert result == []
    assert conn.cursor_obj.executed == []


def test_service_handles_tuple_rows_and_nullable_aggregates() -> None:
    row_tuple = (
        datetime(2026, 12, 6, 9, 0, tzinfo=timezone.utc),
        "usr_sparse_01",
        None,
        None,
        None,
        None,
        21.0,
        20.5,
        21.5,
        None,
        None,
        None,
        None,
        80.0,
        2,
        1,
    )
    description = [(col,) for col in HISTORY_POINT_COLUMNS]
    conn = FakeConnection(rows=[row_tuple], description=description)

    result = get_plant_history(conn, "usr_sparse_01", history_range=HistoryRange.HOURS_24)

    assert len(result) == 1
    point = result[0]
    assert point.plant_entity_id == "usr_sparse_01"
    assert point.avg_soil_moisture is None
    assert point.avg_temperature == 21.0
    assert point.battery == 80.0
    assert point.total_samples == 2
    assert point.ok_samples == 1


# ---------------------------------------------------------------------------
# HTTP endpoint unit tests (GET /plants/{plant_entity_id}/history)
# ---------------------------------------------------------------------------


def test_get_history_defaults_to_24h(client: TestClient) -> None:
    rows = [
        _sample_history_row(datetime(2026, 12, 6, 10, 0, tzinfo=timezone.utc)),
        _sample_history_row(
            datetime(2026, 12, 6, 11, 0, tzinfo=timezone.utc),
            avg_soil_moisture=52.9,
        ),
    ]
    conn = FakeConnection(rows=rows)
    app.dependency_overrides[get_db] = lambda: conn

    response = client.get("/plants/usr_9f8a_s01/history")

    assert response.status_code == 200
    payload = response.json()
    assert len(payload) == 2
    assert payload[0]["plant_entity_id"] == "usr_9f8a_s01"
    assert payload[0]["avg_soil_moisture"] == 53.4
    assert payload[1]["avg_soil_moisture"] == 52.9
    assert payload[0]["dli"] == 6.2
    assert payload[0]["battery"] == 94.0

    assert conn.cursor_obj.executed[0] == (
        PLANT_HISTORY_HOURLY_SQL,
        ("usr_9f8a_s01", 24),
    )


def test_get_history_7d_and_30d_ranges(client: TestClient) -> None:
    conn = FakeConnection(rows=[_sample_history_row()])
    app.dependency_overrides[get_db] = lambda: conn

    resp_7d = client.get("/plants/usr_9f8a_s01/history?range=7d")
    assert resp_7d.status_code == 200
    assert conn.cursor_obj.executed[-1] == (
        PLANT_HISTORY_HOURLY_SQL,
        ("usr_9f8a_s01", 168),
    )

    resp_30d = client.get("/plants/usr_9f8a_s01/history?range=30d")
    assert resp_30d.status_code == 200
    assert conn.cursor_obj.executed[-1] == (
        PLANT_HISTORY_DAILY_SQL,
        ("usr_9f8a_s01", 30),
    )


def test_get_history_trims_entity_id_and_returns_empty_list_when_not_found(
    client: TestClient,
) -> None:
    conn = FakeConnection(rows=[])
    app.dependency_overrides[get_db] = lambda: conn

    response = client.get("/plants/%20unknown_plant%20/history?range=24h")

    assert response.status_code == 200
    assert response.json() == []
    assert conn.cursor_obj.executed[0] == (
        PLANT_HISTORY_HOURLY_SQL,
        ("unknown_plant", 24),
    )


def test_get_history_validation_errors(client: TestClient) -> None:
    conn = FakeConnection(rows=[])
    app.dependency_overrides[get_db] = lambda: conn

    # Unsupported range values
    assert client.get("/plants/usr_9f8a_s01/history?range=12h").status_code == 422
    assert client.get("/plants/usr_9f8a_s01/history?range=1y").status_code == 422

    # Whitespace-only plant_entity_id
    assert client.get("/plants/%20%20/history?range=24h").status_code == 422

    assert conn.cursor_obj.executed == []


def test_get_history_returns_503_when_db_unavailable(
    client: TestClient,
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    def _raise_connect_error(*args: Any, **kwargs: Any) -> Any:
        raise psycopg.OperationalError("connection refused")

    monkeypatch.setattr(psycopg, "connect", _raise_connect_error)

    response = client.get("/plants/usr_9f8a_s01/history?range=24h")

    assert response.status_code == 503
    assert response.json()["detail"] == "Database connection unavailable."
