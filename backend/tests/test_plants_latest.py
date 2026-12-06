from collections.abc import Generator
from datetime import datetime, timezone
from typing import Any

import psycopg
import pytest
from fastapi.testclient import TestClient

from app.api.routes.plants import MAX_PLANT_IDS
from app.db.session import get_db
from app.main import app
from app.services.telemetry import (
    LATEST_METRIC_COLUMNS,
    LATEST_PLANTS_SQL,
    LATEST_PLANTS_WITH_WINDOW_SQL,
    get_latest_plant_metrics,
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


def _sample_metric_row(
    plant_entity_id: str = "usr_9f8a_s01",
    species: str = "monstera deliciosa",
    plant_state: str = "ok",
    soil_moisture: float = 54.2,
    battery: float = 94.0,
) -> dict[str, Any]:
    return {
        "plant_entity_id": plant_entity_id,
        "time": datetime(2026, 12, 6, 12, 0, tzinfo=timezone.utc),
        "species": species,
        "plant_state": plant_state,
        "soil_moisture": soil_moisture,
        "temperature": 22.8,
        "air_humidity": 58.0,
        "illuminance": 1450.0,
        "dli": 6.4,
        "vapour_pressure_deficit": 0.92,
        "moisture_status": "ok",
        "temperature_status": "ok",
        "illuminance_status": "ok",
        "humidity_status": "ok",
        "dli_status": "ok",
        "vpd_status": "ok",
        "battery": battery,
    }


@pytest.fixture
def client() -> Generator[TestClient, None, None]:
    yield TestClient(app)
    app.dependency_overrides.clear()


# ---------------------------------------------------------------------------
# Service layer unit tests (SQL structure, parameters, row mapping)
# ---------------------------------------------------------------------------


def test_service_uses_distinct_on_with_default_24h_window() -> None:
    rows = [
        _sample_metric_row("usr_9f8a_s01", "monstera deliciosa"),
        _sample_metric_row("zlati_potos", "epipremnum aureum", soil_moisture=42.5),
    ]
    conn = FakeConnection(rows=rows)

    result = get_latest_plant_metrics(conn, ["usr_9f8a_s01", "zlati_potos"])

    assert len(result) == 2
    assert result[0].plant_entity_id == "usr_9f8a_s01"
    assert result[1].plant_entity_id == "zlati_potos"
    assert result[1].soil_moisture == 42.5

    assert len(conn.cursor_obj.executed) == 1
    query, params = conn.cursor_obj.executed[0]
    assert query == LATEST_PLANTS_WITH_WINDOW_SQL
    assert "SELECT DISTINCT ON (plant_entity_id)" in query
    assert "ORDER BY plant_entity_id, time DESC" in query
    assert "plant_entity_id = ANY(%s)" in query
    assert params == (["usr_9f8a_s01", "zlati_potos"], 24)


def test_service_supports_unbounded_stale_query() -> None:
    conn = FakeConnection(rows=[_sample_metric_row()])

    result = get_latest_plant_metrics(conn, ["usr_9f8a_s01"], max_age_hours=None)

    assert len(result) == 1
    query, params = conn.cursor_obj.executed[0]
    assert query == LATEST_PLANTS_SQL
    assert "make_interval" not in query
    assert params == (["usr_9f8a_s01"],)


def test_service_handles_empty_plant_ids_without_db_query() -> None:
    conn = FakeConnection(rows=[])

    result = get_latest_plant_metrics(conn, [])

    assert result == []
    assert conn.cursor_obj.executed == []


def test_service_handles_nullable_fields_and_tuple_rows() -> None:
    row_tuple = (
        "usr_partial_01",
        datetime(2026, 12, 6, 11, 0, tzinfo=timezone.utc),
        None,
        "unavailable",
        None,
        None,
        None,
        None,
        None,
        None,
        None,
        None,
        None,
        None,
        None,
        None,
        12.5,
    )
    description = [(col,) for col in LATEST_METRIC_COLUMNS]
    conn = FakeConnection(rows=[row_tuple], description=description)

    result = get_latest_plant_metrics(conn, ["usr_partial_01"])

    assert len(result) == 1
    metric = result[0]
    assert metric.plant_entity_id == "usr_partial_01"
    assert metric.plant_state == "unavailable"
    assert metric.soil_moisture is None
    assert metric.battery == 12.5


# ---------------------------------------------------------------------------
# HTTP endpoint unit tests (GET /plants/latest)
# ---------------------------------------------------------------------------


def test_get_latest_plants_comma_separated(client: TestClient) -> None:
    rows = [
        _sample_metric_row("monstera_01", "monstera deliciosa", soil_moisture=54.2),
        _sample_metric_row(
            "zlati_potos",
            "epipremnum aureum",
            plant_state="problem",
            soil_moisture=18.4,
            battery=88.0,
        ),
    ]
    conn = FakeConnection(rows=rows)
    app.dependency_overrides[get_db] = lambda: conn

    response = client.get("/plants/latest?plant_ids=zlati_potos,monstera_01")

    assert response.status_code == 200
    payload = response.json()
    assert len(payload) == 2
    assert payload[0]["plant_entity_id"] == "monstera_01"
    assert payload[0]["species"] == "monstera deliciosa"
    assert payload[0]["soil_moisture"] == 54.2
    assert payload[0]["vapour_pressure_deficit"] == 0.92
    assert payload[0]["moisture_status"] == "ok"
    assert payload[1]["plant_entity_id"] == "zlati_potos"
    assert payload[1]["plant_state"] == "problem"
    assert payload[1]["battery"] == 88.0

    _, params = conn.cursor_obj.executed[0]
    assert params == (["zlati_potos", "monstera_01"], 24)


def test_get_latest_plants_repeated_and_deduplicated_ids(client: TestClient) -> None:
    conn = FakeConnection(rows=[_sample_metric_row("usr_9f8a_s01")])
    app.dependency_overrides[get_db] = lambda: conn

    response = client.get(
        "/plants/latest?plant_ids= usr_9f8a_s01 , zlati_potos &plant_ids=usr_9f8a_s01"
    )

    assert response.status_code == 200
    _, params = conn.cursor_obj.executed[0]
    assert params == (["usr_9f8a_s01", "zlati_potos"], 24)


def test_get_latest_plants_custom_max_age_and_include_stale(client: TestClient) -> None:
    conn = FakeConnection(rows=[_sample_metric_row("usr_9f8a_s01")])
    app.dependency_overrides[get_db] = lambda: conn

    resp_window = client.get("/plants/latest?plant_ids=usr_9f8a_s01&max_age_hours=72")
    assert resp_window.status_code == 200
    assert conn.cursor_obj.executed[-1] == (
        LATEST_PLANTS_WITH_WINDOW_SQL,
        (["usr_9f8a_s01"], 72),
    )

    resp_stale = client.get("/plants/latest?plant_ids=usr_9f8a_s01&include_stale=true")
    assert resp_stale.status_code == 200
    assert conn.cursor_obj.executed[-1] == (
        LATEST_PLANTS_SQL,
        (["usr_9f8a_s01"],),
    )


def test_get_latest_plants_returns_empty_list_when_none_found(client: TestClient) -> None:
    conn = FakeConnection(rows=[])
    app.dependency_overrides[get_db] = lambda: conn

    response = client.get("/plants/latest?plant_ids=unknown_sensor")

    assert response.status_code == 200
    assert response.json() == []


def test_get_latest_plants_validation_errors(client: TestClient) -> None:
    conn = FakeConnection(rows=[])
    app.dependency_overrides[get_db] = lambda: conn

    # Missing required query parameter
    assert client.get("/plants/latest").status_code == 422

    # Blank / whitespace-only plant_ids
    assert client.get("/plants/latest?plant_ids= , ").status_code == 422

    # Invalid max_age_hours (< 1)
    assert client.get("/plants/latest?plant_ids=usr_9f8a_s01&max_age_hours=0").status_code == 422

    # Too many plant_ids requested at once
    too_many = ",".join(f"sensor_{i}" for i in range(MAX_PLANT_IDS + 1))
    assert client.get(f"/plants/latest?plant_ids={too_many}").status_code == 422

    assert conn.cursor_obj.executed == []


def test_get_latest_plants_returns_503_when_db_unavailable(
    client: TestClient,
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    def _raise_connect_error(*args: Any, **kwargs: Any) -> Any:
        raise psycopg.OperationalError("connection refused")

    monkeypatch.setattr(psycopg, "connect", _raise_connect_error)

    response = client.get("/plants/latest?plant_ids=usr_9f8a_s01")

    assert response.status_code == 503
    assert response.json()["detail"] == "Database connection unavailable."
