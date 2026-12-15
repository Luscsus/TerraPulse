from __future__ import annotations

import asyncio
import json
import sys
from pathlib import Path

import pytest

INFRA_DIR = Path(__file__).resolve().parents[1]
if str(INFRA_DIR) not in sys.path:
    sys.path.insert(0, str(INFRA_DIR))

from mqtt_broker_simulator import (  # noqa: E402
    SimulatedMqttBroker,
    parse_sensor_payload,
    topic_matches_filter,
)
from simulate_sensors import (  # noqa: E402
    SensorConfig,
    publish_mqtt_messages,
    simulate_live_sensors,
)


def test_topic_matches_filter() -> None:
    assert topic_matches_filter("terrapulse/sensors/zlati_potos", "terrapulse/sensors/+")
    assert topic_matches_filter("terrapulse/sensors/zlati_potos", "terrapulse/#")
    assert topic_matches_filter("terrapulse/sensors/zlati_potos", "#")
    assert not topic_matches_filter("terrapulse/sensors/a/b", "terrapulse/sensors/+")
    assert not topic_matches_filter("other/sensors/zlati_potos", "terrapulse/sensors/+")


def test_parse_sensor_payload_contract() -> None:
    payload = json.dumps(
        {
            "plant_entity_id": "zlati_potos",
            "species": "Epipremnum aureum",
            "plant_state": "ok",
            "soil_moisture": 42.5,
            "temperature": 23.1,
            "air_humidity": 58.0,
            "illuminance": 850.0,
            "dli": 12.4,
            "vapour_pressure_deficit": 1.18,
            "battery": 95.0,
            "moisture_status": "ok",
            "temperature_status": "ok",
            "illuminance_status": "ok",
            "humidity_status": "ok",
            "dli_status": "ok",
            "vpd_status": "ok",
        }
    ).encode("utf-8")

    row = parse_sensor_payload("terrapulse/sensors/zlati_potos", payload)
    assert row is not None
    assert row["plant_entity_id"] == "zlati_potos"
    assert row["species"] == "Epipremnum aureum"
    assert row["soil_moisture"] == 42.5
    assert row["battery"] == 95.0
    assert row["time"].tzinfo is not None

    # Ignores unrelated topics
    assert parse_sensor_payload("other/topic", payload) is None


def test_simulated_sensor_publishes_to_mqtt_broker_simulator() -> None:
    received: list[dict] = []

    async def _run() -> None:
        broker = SimulatedMqttBroker(
            host="127.0.0.1",
            port=0,
            on_metric=received.append,
        )
        await broker.start()
        try:
            port = broker.bound_port

            def _publish() -> int:
                return simulate_live_sensors(
                    sensors=(SensorConfig("test_monstera_01", "monstera deliciosa"),),
                    interval_seconds=0.1,
                    max_iterations=2,
                    seed=42,
                    transport="mqtt",
                    mqtt_host="127.0.0.1",
                    mqtt_port=port,
                )

            emitted = await asyncio.to_thread(_publish)
            assert emitted == 2
            # Give the broker loop a brief tick to finish processing
            await asyncio.sleep(0.05)
        finally:
            await broker.stop()

    asyncio.run(_run())

    assert len(received) == 2
    assert all(row["plant_entity_id"] == "test_monstera_01" for row in received)
    assert all(row["species"] == "monstera deliciosa" for row in received)
    assert all(isinstance(row["soil_moisture"], float) for row in received)


def test_publish_mqtt_messages_qos1_roundtrip() -> None:
    received: list[dict] = []

    async def _run() -> None:
        broker = SimulatedMqttBroker(
            host="127.0.0.1",
            port=0,
            on_metric=received.append,
        )
        await broker.start()
        try:
            payload = json.dumps({"soil_moisture": 51.0, "plant_state": "ok"}).encode("utf-8")
            await asyncio.to_thread(
                publish_mqtt_messages,
                "127.0.0.1",
                broker.bound_port,
                [("terrapulse/sensors/fallback_id_plant", payload)],
                qos=1,
            )
            await asyncio.sleep(0.05)
        finally:
            await broker.stop()

    asyncio.run(_run())

    assert len(received) == 1
    # plant_entity_id falls back to topic suffix when omitted from JSON
    assert received[0]["plant_entity_id"] == "fallback_id_plant"
    assert received[0]["soil_moisture"] == 51.0
