#!/usr/bin/env python3
"""TerraPulse MQTT Broker Simulator (MQTT 3.1.1 -> TimescaleDB).

Lightweight asyncio MQTT 3.1.1 broker that listens on TCP port 1883 (default),
accepts JSON telemetry published by real or simulated sensors on
``terrapulse/sensors/<plant_entity_id>``, forwards messages to any subscribed
MQTT clients, and persists readings directly into TimescaleDB's
``plant_metrics`` hypertable.

Usage examples:
  # Listen on 0.0.0.0:1883 and write into local TimescaleDB
  python infra/mqtt_broker_simulator.py

  # Custom port and database URL
  python infra/mqtt_broker_simulator.py --port 1883 --database-url postgresql://postgres:terrapulse123@localhost:5432/terrapulse

  # Dry-run mode (accept MQTT traffic and log parsed rows without writing to DB)
  python infra/mqtt_broker_simulator.py --dry-run
"""

from __future__ import annotations

import argparse
import asyncio
import json
import logging
import os
import signal
import struct
import sys
from datetime import datetime, timezone
from typing import Any, Callable, Sequence

DEFAULT_MQTT_HOST = os.getenv("MQTT_HOST", "0.0.0.0")
DEFAULT_MQTT_PORT = int(os.getenv("MQTT_PORT", "1883"))
DEFAULT_TOPIC_PREFIX = os.getenv("MQTT_TOPIC_PREFIX", "terrapulse/sensors")
DEFAULT_DATABASE_URL = os.getenv(
    "DATABASE_URL",
    "postgresql://postgres:terrapulse123@localhost:5432/terrapulse",
)

# MQTT 3.1.1 control packet types
PKT_CONNECT = 1
PKT_CONNACK = 2
PKT_PUBLISH = 3
PKT_PUBACK = 4
PKT_PUBREC = 5
PKT_PUBREL = 6
PKT_PUBCOMP = 7
PKT_SUBSCRIBE = 8
PKT_SUBACK = 9
PKT_UNSUBSCRIBE = 10
PKT_UNSUBACK = 11
PKT_PINGREQ = 12
PKT_PINGRESP = 13
PKT_DISCONNECT = 14

INSERT_METRIC_SQL = """
INSERT INTO plant_metrics (
    time,
    plant_entity_id,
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
) VALUES (
    %(time)s,
    %(plant_entity_id)s,
    %(species)s,
    %(plant_state)s,
    %(soil_moisture)s,
    %(temperature)s,
    %(air_humidity)s,
    %(illuminance)s,
    %(dli)s,
    %(vapour_pressure_deficit)s,
    %(moisture_status)s,
    %(temperature_status)s,
    %(illuminance_status)s,
    %(humidity_status)s,
    %(dli_status)s,
    %(vpd_status)s,
    %(battery)s
)
"""

FLOAT_FIELDS = (
    "soil_moisture",
    "temperature",
    "air_humidity",
    "illuminance",
    "dli",
    "vapour_pressure_deficit",
    "battery",
)

TEXT_FIELDS = (
    "species",
    "plant_state",
    "moisture_status",
    "temperature_status",
    "illuminance_status",
    "humidity_status",
    "dli_status",
    "vpd_status",
)

logger = logging.getLogger("terrapulse.mqtt_broker")


def encode_remaining_length(length: int) -> bytes:
    """Encode an MQTT variable-byte Remaining Length integer."""
    if length < 0:
        raise ValueError("Remaining length cannot be negative.")
    out = bytearray()
    while True:
        encoded = length % 128
        length //= 128
        if length > 0:
            encoded |= 0x80
        out.append(encoded)
        if length == 0:
            break
    return bytes(out)


async def read_remaining_length(reader: asyncio.StreamReader) -> int:
    """Read and decode an MQTT variable-byte Remaining Length integer."""
    multiplier = 1
    value = 0
    for _ in range(4):
        raw = await reader.readexactly(1)
        encoded = raw[0]
        value += (encoded & 0x7F) * multiplier
        if (encoded & 0x80) == 0:
            return value
        multiplier *= 128
    raise ValueError("Malformed MQTT Remaining Length (>4 bytes).")


def decode_utf8_string(data: bytes, offset: int) -> tuple[str, int]:
    """Decode a 2-byte length-prefixed UTF-8 string from MQTT packet bytes."""
    if offset + 2 > len(data):
        raise ValueError("Truncated MQTT UTF-8 string length.")
    (str_len,) = struct.unpack("!H", data[offset : offset + 2])
    offset += 2
    if offset + str_len > len(data):
        raise ValueError("Truncated MQTT UTF-8 string payload.")
    return data[offset : offset + str_len].decode("utf-8"), offset + str_len


def build_publish_packet(topic: str, payload: bytes) -> bytes:
    """Build a QoS 0 MQTT PUBLISH packet for forwarding to subscribers."""
    topic_bytes = topic.encode("utf-8")
    body = struct.pack("!H", len(topic_bytes)) + topic_bytes + payload
    return bytes([PKT_PUBLISH << 4]) + encode_remaining_length(len(body)) + body


def topic_matches_filter(topic: str, topic_filter: str) -> bool:
    """Return True if ``topic`` matches an MQTT wildcard filter (``+``, ``#``)."""
    if topic_filter == "#":
        return True
    topic_parts = topic.split("/")
    filter_parts = topic_filter.split("/")

    for idx, f_part in enumerate(filter_parts):
        if f_part == "#":
            return True
        if idx >= len(topic_parts):
            return False
        if f_part != "+" and f_part != topic_parts[idx]:
            return False
    return len(topic_parts) == len(filter_parts)


def _parse_optional_timestamp(value: Any) -> datetime:
    if value is None:
        return datetime.now(timezone.utc)
    if isinstance(value, datetime):
        return value.astimezone(timezone.utc) if value.tzinfo else value.replace(tzinfo=timezone.utc)
    if isinstance(value, (int, float)):
        return datetime.fromtimestamp(float(value), tz=timezone.utc)
    if isinstance(value, str):
        normalized = value.strip()
        if normalized.endswith("Z"):
            normalized = normalized[:-1] + "+00:00"
        dt = datetime.fromisoformat(normalized)
        return dt.astimezone(timezone.utc) if dt.tzinfo else dt.replace(tzinfo=timezone.utc)
    raise ValueError(f"Unsupported timestamp value: {value!r}")


def _to_optional_float(value: Any) -> float | None:
    if value is None:
        return None
    return float(value)


def _to_optional_str(value: Any) -> str | None:
    if value is None:
        return None
    return str(value)


def parse_sensor_payload(
    topic: str,
    payload: bytes,
    *,
    topic_prefix: str = DEFAULT_TOPIC_PREFIX,
) -> dict[str, Any] | None:
    """Parse a TerraPulse MQTT sensor JSON message into a ``plant_metrics`` row.

    Returns ``None`` if the topic does not match ``<topic_prefix>/<entity_id>``.
    Raises ``ValueError`` if the payload is not valid JSON or lacks a
    ``plant_entity_id``.
    """
    prefix = topic_prefix.rstrip("/") + "/"
    if not topic.startswith(prefix):
        return None

    topic_entity_id = topic[len(prefix) :].strip()
    if "/" in topic_entity_id:
        return None

    try:
        raw = json.loads(payload.decode("utf-8"))
    except (UnicodeDecodeError, json.JSONDecodeError) as exc:
        raise ValueError(f"Invalid JSON payload on topic '{topic}': {exc}") from exc

    if not isinstance(raw, dict):
        raise ValueError(f"Expected JSON object on topic '{topic}', got {type(raw).__name__}.")

    entity_id = str(raw.get("plant_entity_id") or topic_entity_id).strip()
    if not entity_id:
        raise ValueError(f"Missing plant_entity_id in topic '{topic}' and payload.")

    row: dict[str, Any] = {
        "time": _parse_optional_timestamp(raw.get("time")),
        "plant_entity_id": entity_id,
    }
    for field in TEXT_FIELDS:
        row[field] = _to_optional_str(raw.get(field))
    for field in FLOAT_FIELDS:
        row[field] = _to_optional_float(raw.get(field))
    return row


class TimescaleMetricWriter:
    """Thread-safe synchronous TimescaleDB writer for ``plant_metrics`` rows."""

    def __init__(self, database_url: str = DEFAULT_DATABASE_URL) -> None:
        self.database_url = database_url

    def write(self, row: dict[str, Any]) -> None:
        try:
            import psycopg
        except ImportError as exc:
            raise RuntimeError(
                "psycopg is required to write to TimescaleDB. "
                "Install it with: pip install 'psycopg[binary]>=3.2.0'"
            ) from exc

        with psycopg.connect(self.database_url) as conn:
            with conn.cursor() as cur:
                cur.execute(INSERT_METRIC_SQL, row)
            conn.commit()


class SimulatedMqttBroker:
    """Asyncio MQTT 3.1.1 broker that persists TerraPulse telemetry to TimescaleDB."""

    def __init__(
        self,
        *,
        host: str = DEFAULT_MQTT_HOST,
        port: int = DEFAULT_MQTT_PORT,
        topic_prefix: str = DEFAULT_TOPIC_PREFIX,
        database_url: str = DEFAULT_DATABASE_URL,
        dry_run: bool = False,
        on_metric: Callable[[dict[str, Any]], None] | None = None,
    ) -> None:
        self.host = host
        self.port = port
        self.topic_prefix = topic_prefix
        self.dry_run = dry_run
        self._writer = None if (dry_run or on_metric is not None) else TimescaleMetricWriter(database_url)
        self._on_metric = on_metric
        self._server: asyncio.AbstractServer | None = None
        self._subscriptions: dict[asyncio.StreamWriter, set[str]] = {}
        self.messages_received = 0
        self.metrics_saved = 0

    @property
    def bound_port(self) -> int:
        if self._server is None or not self._server.sockets:
            return self.port
        return int(self._server.sockets[0].getsockname()[1])

    async def start(self) -> None:
        self._server = await asyncio.start_server(
            self._handle_client,
            host=self.host,
            port=self.port,
        )
        logger.info(
            "TerraPulse MQTT broker simulator listening on %s:%d (topic prefix: '%s/*' -> %s)",
            self.host,
            self.bound_port,
            self.topic_prefix.rstrip("/"),
            "dry-run" if self.dry_run else "TimescaleDB",
        )

    async def stop(self) -> None:
        if self._server is not None:
            self._server.close()
            await self._server.wait_closed()
            self._server = None
        for writer in list(self._subscriptions):
            writer.close()
        self._subscriptions.clear()
        logger.info(
            "MQTT broker simulator stopped (received=%d, saved=%d).",
            self.messages_received,
            self.metrics_saved,
        )

    async def _persist_metric(self, row: dict[str, Any]) -> None:
        if self._on_metric is not None:
            self._on_metric(row)
        elif self.dry_run:
            logger.info("[dry-run] Would insert into plant_metrics: %s", row)
        elif self._writer is not None:
            await asyncio.to_thread(self._writer.write, row)
        self.metrics_saved += 1

    async def _forward_to_subscribers(self, topic: str, payload: bytes) -> None:
        packet = build_publish_packet(topic, payload)
        stale: list[asyncio.StreamWriter] = []
        for sub_writer, filters in list(self._subscriptions.items()):
            if any(topic_matches_filter(topic, f) for f in filters):
                try:
                    sub_writer.write(packet)
                    await sub_writer.drain()
                except OSError:
                    stale.append(sub_writer)
        for sub_writer in stale:
            self._subscriptions.pop(sub_writer, None)

    async def _handle_publish(
        self,
        flags: int,
        body: bytes,
        writer: asyncio.StreamWriter,
    ) -> None:
        qos = (flags >> 1) & 0x03
        topic, offset = decode_utf8_string(body, 0)
        packet_id: int | None = None
        if qos > 0:
            if offset + 2 > len(body):
                raise ValueError("Truncated MQTT PUBLISH packet identifier.")
            (packet_id,) = struct.unpack("!H", body[offset : offset + 2])
            offset += 2
        payload = body[offset:]
        self.messages_received += 1

        try:
            row = parse_sensor_payload(topic, payload, topic_prefix=self.topic_prefix)
            if row is not None:
                await self._persist_metric(row)
                logger.info(
                    "Saved MQTT telemetry topic=%s entity=%s moisture=%s temp=%s state=%s",
                    topic,
                    row["plant_entity_id"],
                    row["soil_moisture"],
                    row["temperature"],
                    row["plant_state"],
                )
            else:
                logger.debug("Ignored non-telemetry topic '%s'", topic)
        except Exception:
            logger.exception("Failed to process MQTT payload on topic '%s'", topic)

        await self._forward_to_subscribers(topic, payload)

        if qos == 1 and packet_id is not None:
            writer.write(struct.pack("!BBH", PKT_PUBACK << 4, 2, packet_id))
            await writer.drain()
        elif qos == 2 and packet_id is not None:
            writer.write(struct.pack("!BBH", PKT_PUBREC << 4, 2, packet_id))
            await writer.drain()

    async def _handle_subscribe(self, body: bytes, writer: asyncio.StreamWriter) -> None:
        if len(body) < 2:
            raise ValueError("Truncated MQTT SUBSCRIBE packet.")
        (packet_id,) = struct.unpack("!H", body[:2])
        offset = 2
        granted_qos: list[int] = []
        subs = self._subscriptions.setdefault(writer, set())
        while offset < len(body):
            topic_filter, offset = decode_utf8_string(body, offset)
            if offset >= len(body):
                raise ValueError("Truncated MQTT SUBSCRIBE QoS byte.")
            requested_qos = body[offset] & 0x03
            offset += 1
            subs.add(topic_filter)
            granted_qos.append(min(requested_qos, 1))
            logger.info("Client subscribed to '%s'", topic_filter)

        payload = struct.pack("!H", packet_id) + bytes(granted_qos)
        packet = bytes([PKT_SUBACK << 4]) + encode_remaining_length(len(payload)) + payload
        writer.write(packet)
        await writer.drain()

    async def _handle_unsubscribe(self, body: bytes, writer: asyncio.StreamWriter) -> None:
        if len(body) < 2:
            raise ValueError("Truncated MQTT UNSUBSCRIBE packet.")
        (packet_id,) = struct.unpack("!H", body[:2])
        offset = 2
        subs = self._subscriptions.get(writer, set())
        while offset < len(body):
            topic_filter, offset = decode_utf8_string(body, offset)
            subs.discard(topic_filter)
        writer.write(struct.pack("!BBH", PKT_UNSUBACK << 4, 2, packet_id))
        await writer.drain()

    async def _handle_client(
        self,
        reader: asyncio.StreamReader,
        writer: asyncio.StreamWriter,
    ) -> None:
        peer = writer.get_extra_info("peername")
        logger.debug("MQTT client connected: %s", peer)
        try:
            while True:
                header = await reader.readexactly(1)
                first_byte = header[0]
                packet_type = first_byte >> 4
                flags = first_byte & 0x0F
                remaining_len = await read_remaining_length(reader)
                body = await reader.readexactly(remaining_len) if remaining_len > 0 else b""

                if packet_type == PKT_CONNECT:
                    writer.write(bytes([PKT_CONNACK << 4, 2, 0, 0]))
                    await writer.drain()
                elif packet_type == PKT_PUBLISH:
                    await self._handle_publish(flags, body, writer)
                elif packet_type == PKT_PUBREL:
                    if len(body) >= 2:
                        (packet_id,) = struct.unpack("!H", body[:2])
                        writer.write(struct.pack("!BBH", PKT_PUBCOMP << 4, 2, packet_id))
                        await writer.drain()
                elif packet_type == PKT_SUBSCRIBE:
                    await self._handle_subscribe(body, writer)
                elif packet_type == PKT_UNSUBSCRIBE:
                    await self._handle_unsubscribe(body, writer)
                elif packet_type == PKT_PINGREQ:
                    writer.write(bytes([PKT_PINGRESP << 4, 0]))
                    await writer.drain()
                elif packet_type == PKT_DISCONNECT:
                    break
        except (asyncio.IncompleteReadError, ConnectionResetError):
            pass
        except Exception:
            logger.exception("Error handling MQTT client %s", peer)
        finally:
            self._subscriptions.pop(writer, None)
            writer.close()
            try:
                await writer.wait_closed()
            except OSError:
                pass
            logger.debug("MQTT client disconnected: %s", peer)


async def run_broker(
    *,
    host: str = DEFAULT_MQTT_HOST,
    port: int = DEFAULT_MQTT_PORT,
    topic_prefix: str = DEFAULT_TOPIC_PREFIX,
    database_url: str = DEFAULT_DATABASE_URL,
    dry_run: bool = False,
) -> None:
    broker = SimulatedMqttBroker(
        host=host,
        port=port,
        topic_prefix=topic_prefix,
        database_url=database_url,
        dry_run=dry_run,
    )
    await broker.start()

    stop_event = asyncio.Event()
    loop = asyncio.get_running_loop()
    for sig in (signal.SIGINT, signal.SIGTERM):
        try:
            loop.add_signal_handler(sig, stop_event.set)
        except NotImplementedError:
            pass

    try:
        await stop_event.wait()
    finally:
        await broker.stop()


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        description="TerraPulse MQTT 3.1.1 broker simulator that saves sensor telemetry to TimescaleDB.",
    )
    parser.add_argument(
        "--host",
        default=DEFAULT_MQTT_HOST,
        help="Bind host (default: $MQTT_HOST or 0.0.0.0).",
    )
    parser.add_argument(
        "--port",
        type=int,
        default=DEFAULT_MQTT_PORT,
        help="TCP port to listen on (default: $MQTT_PORT or 1883).",
    )
    parser.add_argument(
        "--topic-prefix",
        default=DEFAULT_TOPIC_PREFIX,
        help="MQTT topic prefix for sensor telemetry (default: terrapulse/sensors).",
    )
    parser.add_argument(
        "--database-url",
        default=DEFAULT_DATABASE_URL,
        help="TimescaleDB connection URL (default: $DATABASE_URL or local DB).",
    )
    parser.add_argument(
        "--dry-run",
        action="store_true",
        help="Accept MQTT messages and log parsed metrics without writing to TimescaleDB.",
    )
    return parser


def main(argv: Sequence[str] | None = None) -> int:
    logging.basicConfig(
        level=logging.INFO,
        format="%(asctime)s %(levelname)s [%(name)s] %(message)s",
    )
    args = build_parser().parse_args(argv)
    asyncio.run(
        run_broker(
            host=args.host,
            port=args.port,
            topic_prefix=args.topic_prefix,
            database_url=args.database_url,
            dry_run=args.dry_run,
        )
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
