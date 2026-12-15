#!/usr/bin/env python3
"""TerraPulse realistic hourly IoT plant sensor simulator for TimescaleDB.

Provides two core functions (also usable via CLI):
  1. ``backfill_sensor_data``: Backfills realistic, semi-random hourly readings
     for a selected time period into TimescaleDB and refreshes continuous
     aggregates.
  2. ``simulate_live_sensors``: Continuously simulates plant sensors sending
     realistic readings once per hour (configurable interval, defaults to 3600s).

Data model (matches ``plant_metrics`` in ``infra/init-db/01_init.sql``):
  {
    "plant_entity_id": "usr_9f8a_s01",
    "species": "monstera deliciosa",
    "plant_state": "ok",
    "soil_moisture": 54.2,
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
    "battery": 94.0
  }

Usage examples:
  # Backfill the last 14 days for the default Monstera sensor
  python infra/simulate_sensors.py backfill --days 14

  # Backfill an explicit UTC time range for multiple sensors
  python infra/simulate_sensors.py backfill \\
      --start 2026-11-01T00:00:00Z \\
      --end 2026-12-01T00:00:00Z \\
      --sensor "usr_9f8a_s01:monstera deliciosa" \\
      --sensor "usr_9f8a_s02:epipremnum aureum"

  # Run live hourly sensor simulation (writes once per hour)
  python infra/simulate_sensors.py live

  # Preview simulated payloads without connecting to a database
  python infra/simulate_sensors.py backfill --days 2 --dry-run
"""

from __future__ import annotations

import argparse
import json
import logging
import math
import os
import random
import signal
import socket
import struct
import sys
import threading
from dataclasses import dataclass
from datetime import datetime, timedelta, timezone
from typing import Any, Callable, Iterable, Sequence

DEFAULT_DATABASE_URL = os.getenv(
    "DATABASE_URL",
    "postgresql://postgres:terrapulse123@localhost:5432/terrapulse",
)
DEFAULT_MQTT_HOST = os.getenv("MQTT_HOST", "localhost")
DEFAULT_MQTT_PORT = int(os.getenv("MQTT_PORT", "1883"))
DEFAULT_MQTT_TOPIC_PREFIX = os.getenv("MQTT_TOPIC_PREFIX", "terrapulse/sensors")
DEFAULT_TRANSPORT = os.getenv("SIMULATOR_TRANSPORT", "db")

# Daylight conversion constant: ~0.0185 umol/m^2/s per lux for natural indoor light
LUX_TO_PPFD = 0.0185
SECONDS_PER_HOUR = 3600.0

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

LATEST_METRIC_SQL = """
SELECT
    time,
    soil_moisture,
    temperature,
    air_humidity,
    dli,
    battery
FROM plant_metrics
WHERE plant_entity_id = %s
ORDER BY time DESC
LIMIT 1
"""

logger = logging.getLogger("terrapulse.simulator")


@dataclass(frozen=True)
class SpeciesProfile:
    """Biological thresholds and realistic indoor baseline parameters for a species."""

    species: str
    min_moisture: float
    max_moisture: float
    min_temp: float
    max_temp: float
    min_humidity: float
    max_humidity: float
    min_day_illuminance: float
    max_illuminance: float
    min_dli: float
    max_dli: float
    min_vpd: float
    max_vpd: float
    # Simulation baseline parameters
    base_temp: float = 22.0
    temp_diurnal_amp: float = 2.0
    base_humidity: float = 56.0
    peak_lux: float = 9000.0
    base_drying_per_hour: float = 0.24
    water_target_moisture: float = 62.0


SPECIES_PROFILES: dict[str, SpeciesProfile] = {
    "monstera deliciosa": SpeciesProfile(
        species="monstera deliciosa",
        min_moisture=25.0,
        max_moisture=65.0,
        min_temp=16.0,
        max_temp=30.0,
        min_humidity=40.0,
        max_humidity=80.0,
        min_day_illuminance=300.0,
        max_illuminance=20000.0,
        min_dli=2.0,
        max_dli=15.0,
        min_vpd=0.4,
        max_vpd=1.6,
        base_temp=22.4,
        temp_diurnal_amp=1.9,
        base_humidity=57.0,
        peak_lux=9500.0,
        base_drying_per_hour=0.25,
        water_target_moisture=61.0,
    ),
    "epipremnum aureum": SpeciesProfile(
        species="epipremnum aureum",
        min_moisture=20.0,
        max_moisture=60.0,
        min_temp=15.0,
        max_temp=30.0,
        min_humidity=35.0,
        max_humidity=80.0,
        min_day_illuminance=200.0,
        max_illuminance=18000.0,
        min_dli=1.5,
        max_dli=14.0,
        min_vpd=0.4,
        max_vpd=1.7,
        base_temp=22.0,
        temp_diurnal_amp=1.8,
        base_humidity=54.0,
        peak_lux=7500.0,
        base_drying_per_hour=0.22,
        water_target_moisture=57.0,
    ),
    "ficus lyrata": SpeciesProfile(
        species="ficus lyrata",
        min_moisture=25.0,
        max_moisture=65.0,
        min_temp=16.0,
        max_temp=29.0,
        min_humidity=40.0,
        max_humidity=75.0,
        min_day_illuminance=500.0,
        max_illuminance=25000.0,
        min_dli=3.5,
        max_dli=18.0,
        min_vpd=0.5,
        max_vpd=1.5,
        base_temp=22.8,
        temp_diurnal_amp=2.1,
        base_humidity=55.0,
        peak_lux=12500.0,
        base_drying_per_hour=0.28,
        water_target_moisture=62.0,
    ),
    "sansevieria trifasciata": SpeciesProfile(
        species="sansevieria trifasciata",
        min_moisture=10.0,
        max_moisture=45.0,
        min_temp=13.0,
        max_temp=32.0,
        min_humidity=25.0,
        max_humidity=75.0,
        min_day_illuminance=150.0,
        max_illuminance=30000.0,
        min_dli=1.0,
        max_dli=20.0,
        min_vpd=0.4,
        max_vpd=2.2,
        base_temp=22.2,
        temp_diurnal_amp=1.7,
        base_humidity=48.0,
        peak_lux=8000.0,
        base_drying_per_hour=0.10,
        water_target_moisture=40.0,
    ),
}


@dataclass(frozen=True)
class SensorConfig:
    """Configuration for a simulated plant sensor."""

    plant_entity_id: str
    species: str = "monstera deliciosa"
    initial_moisture: float | None = None
    initial_battery: float | None = None


DEFAULT_SENSORS: tuple[SensorConfig, ...] = (
    SensorConfig(plant_entity_id="usr_9f8a_s01", species="monstera deliciosa"),
)


@dataclass(frozen=True)
class BackfillResult:
    """Summary returned by ``backfill_sensor_data``."""

    rows_generated: int
    start_time: datetime
    end_time: datetime
    sensor_ids: tuple[str, ...]
    last_reading: dict[str, Any] | None = None


def get_species_profile(species: str) -> SpeciesProfile:
    """Return a known species profile or a sensible indoor-plant default."""
    key = species.strip().lower()
    if key in SPECIES_PROFILES:
        return SPECIES_PROFILES[key]
    default = SPECIES_PROFILES["monstera deliciosa"]
    return SpeciesProfile(
        species=species,
        min_moisture=default.min_moisture,
        max_moisture=default.max_moisture,
        min_temp=default.min_temp,
        max_temp=default.max_temp,
        min_humidity=default.min_humidity,
        max_humidity=default.max_humidity,
        min_day_illuminance=default.min_day_illuminance,
        max_illuminance=default.max_illuminance,
        min_dli=default.min_dli,
        max_dli=default.max_dli,
        min_vpd=default.min_vpd,
        max_vpd=default.max_vpd,
        base_temp=default.base_temp,
        temp_diurnal_amp=default.temp_diurnal_amp,
        base_humidity=default.base_humidity,
        peak_lux=default.peak_lux,
        base_drying_per_hour=default.base_drying_per_hour,
        water_target_moisture=default.water_target_moisture,
    )


def compute_vpd_kpa(
    temperature_c: float,
    air_humidity_pct: float,
    leaf_temp_offset_c: float = -1.5,
) -> float:
    """Calculate leaf-to-air Vapour Pressure Deficit (kPa) via Magnus-Tetens."""
    def svp(temp_c: float) -> float:
        return 0.61078 * math.exp((17.27 * temp_c) / (temp_c + 237.3))

    leaf_svp = svp(temperature_c + leaf_temp_offset_c)
    air_vp = svp(temperature_c) * (max(0.0, min(100.0, air_humidity_pct)) / 100.0)
    return max(0.05, leaf_svp - air_vp)


def _evaluate_range(value: float, low: float, high: float) -> str:
    if value < low:
        return "low"
    if value > high:
        return "high"
    return "ok"


class PlantSensorSimulator:
    """Stateful hourly physics simulator for a single indoor plant sensor."""

    def __init__(
        self,
        config: SensorConfig,
        rng: random.Random | None = None,
    ) -> None:
        self.config = config
        self.profile = get_species_profile(config.species)
        self.rng = rng or random.Random()

        # Stateful physical quantities
        if config.initial_moisture is not None:
            self.soil_moisture = float(config.initial_moisture)
        else:
            self.soil_moisture = self.rng.uniform(
                self.profile.min_moisture + 15.0,
                self.profile.max_moisture - 5.0,
            )

        if config.initial_battery is not None:
            self.battery = float(config.initial_battery)
        else:
            self.battery = self.rng.uniform(92.0, 99.5)

        # Multi-day AR(1) weather & room drift state
        self._temp_drift = self.rng.uniform(-0.8, 0.8)
        self._humidity_drift = self.rng.uniform(-4.0, 4.0)
        self._daily_sky_factor = self.rng.uniform(0.65, 1.15)
        self._current_day: tuple[int, int, int] | None = None
        self._daily_dli = 0.0

        # Watering behavior state (slight randomness in when the owner waters)
        self._next_watering_threshold = self._pick_watering_threshold()

    def _pick_watering_threshold(self) -> float:
        """Pick the moisture level at which the plant will next be watered.

        Usually near min_moisture; occasionally lets moisture dip slightly below
        min_moisture so realistic ``low`` alerts occur now and then.
        """
        if self.rng.random() < 0.35:
            return max(
                5.0,
                self.profile.min_moisture - self.rng.uniform(1.0, 4.5),
            )
        return self.profile.min_moisture + self.rng.uniform(0.5, 5.0)

    def restore_state(
        self,
        *,
        last_time: datetime,
        soil_moisture: float | None,
        dli: float | None,
        battery: float | None,
    ) -> None:
        """Resume simulator state seamlessly from the latest database row."""
        if soil_moisture is not None:
            self.soil_moisture = float(soil_moisture)
        if battery is not None:
            self.battery = float(battery)
        if dli is not None:
            ts = last_time.astimezone(timezone.utc)
            self._current_day = (ts.year, ts.month, ts.day)
            self._daily_dli = max(0.0, float(dli))

    def step(self, timestamp: datetime) -> dict[str, Any]:
        """Advance the simulated sensor by one hour and return the reading dict."""
        ts = timestamp.astimezone(timezone.utc)
        day_key = (ts.year, ts.month, ts.day)
        hour = ts.hour + ts.minute / 60.0

        # Start of a new calendar day: reset DLI and pick new weather sky factor
        if self._current_day != day_key:
            self._current_day = day_key
            self._daily_dli = 0.0
            # Mean-reverting sky factor (overcast ~0.45 to sunny ~1.20)
            self._daily_sky_factor = max(
                0.40,
                min(
                    1.25,
                    0.5 * self._daily_sky_factor
                    + 0.5 * self.rng.uniform(0.50, 1.20),
                ),
            )

        # 1. Slow AR(1) indoor temperature & humidity drift
        self._temp_drift = max(
            -2.5,
            min(2.5, 0.94 * self._temp_drift + self.rng.gauss(0.0, 0.18)),
        )
        self._humidity_drift = max(
            -12.0,
            min(12.0, 0.94 * self._humidity_drift + self.rng.gauss(0.0, 0.85)),
        )

        # 2. Illuminance (lux): smooth daylight arc + evening indoor lamp glow
        sunrise = 6.0
        sunset = 20.0
        if sunrise <= hour <= sunset:
            day_progress = (hour - sunrise) / (sunset - sunrise)
            solar_curve = math.sin(math.pi * day_progress) ** 1.35
            cloud_jitter = self.rng.uniform(0.82, 1.15)
            illuminance = (
                self.profile.peak_lux
                * solar_curve
                * self._daily_sky_factor
                * cloud_jitter
            )
            # Soft indoor ambient floor during twilight hours
            illuminance += self.rng.uniform(20.0, 80.0)
        elif 20.0 < hour <= 22.5:
            # Typical indoor room lighting in the evening
            illuminance = self.rng.uniform(40.0, 160.0)
        else:
            illuminance = self.rng.uniform(0.0, 8.0)

        illuminance = round(max(0.0, illuminance), 1)

        # 3. Daily Light Integral (mol/m^2/day) accumulated hourly
        hourly_dli = illuminance * LUX_TO_PPFD * SECONDS_PER_HOUR / 1_000_000.0
        self._daily_dli += hourly_dli
        dli = round(self._daily_dli, 2)

        # 4. Temperature (C): diurnal cycle peaking around 15:00 + solar warmth
        diurnal_temp = self.profile.temp_diurnal_amp * math.cos(
            2.0 * math.pi * (hour - 15.0) / 24.0
        )
        solar_warming = min(1.2, (illuminance / max(1.0, self.profile.peak_lux)) * 0.9)
        temperature = (
            self.profile.base_temp
            + diurnal_temp
            + self._temp_drift
            + solar_warming
            + self.rng.gauss(0.0, 0.22)
        )
        temperature = round(max(8.0, min(40.0, temperature)), 1)

        # 5. Air Humidity (%): slightly inverse to temperature + drift
        temp_delta = temperature - self.profile.base_temp
        air_humidity = (
            self.profile.base_humidity
            - 1.6 * temp_delta
            + self._humidity_drift
            + self.rng.gauss(0.0, 1.1)
        )
        air_humidity = round(max(18.0, min(92.0, air_humidity)), 1)

        # 6. Vapour Pressure Deficit (kPa) derived from temperature & humidity
        vpd = round(compute_vpd_kpa(temperature, air_humidity), 2)

        # 7. Soil Moisture (%): evapotranspiration decay + realistic watering
        vpd_factor = max(0.3, min(2.0, vpd / 0.95))
        light_factor = min(1.0, illuminance / max(1.0, self.profile.peak_lux))
        drying = (
            self.profile.base_drying_per_hour
            * (0.35 + 0.45 * vpd_factor + 0.35 * light_factor)
            * self.rng.uniform(0.80, 1.25)
        )
        self.soil_moisture = max(5.0, self.soil_moisture - drying)

        # Watering typically happens during waking hours (08:00 - 21:00)
        if (
            self.soil_moisture <= self._next_watering_threshold
            and 8.0 <= hour <= 21.0
            and self.rng.random() < 0.65
        ):
            refill = self.profile.water_target_moisture + self.rng.gauss(0.0, 2.8)
            self.soil_moisture = min(85.0, max(self.soil_moisture + 20.0, refill))
            self._next_watering_threshold = self._pick_watering_threshold()

        soil_moisture = round(
            max(0.0, min(100.0, self.soil_moisture + self.rng.gauss(0.0, 0.15))),
            1,
        )

        # 8. Battery (%): very slow discharge with recharge below 10%
        self.battery -= self.rng.uniform(0.012, 0.028)
        if self.battery < 10.0:
            self.battery = 100.0
        battery = round(max(0.0, min(100.0, self.battery)), 1)

        # 9. Biological status flags & overall plant_state
        moisture_status = _evaluate_range(
            soil_moisture, self.profile.min_moisture, self.profile.max_moisture
        )
        temperature_status = _evaluate_range(
            temperature, self.profile.min_temp, self.profile.max_temp
        )
        humidity_status = _evaluate_range(
            air_humidity, self.profile.min_humidity, self.profile.max_humidity
        )
        vpd_status = _evaluate_range(vpd, self.profile.min_vpd, self.profile.max_vpd)

        if illuminance > self.profile.max_illuminance:
            illuminance_status = "high"
        elif 10.0 <= hour <= 15.0 and illuminance < self.profile.min_day_illuminance:
            illuminance_status = "low"
        else:
            illuminance_status = "ok"

        if dli > self.profile.max_dli:
            dli_status = "high"
        elif hour >= 18.0 and dli < self.profile.min_dli:
            dli_status = "low"
        else:
            dli_status = "ok"

        all_statuses = (
            moisture_status,
            temperature_status,
            illuminance_status,
            humidity_status,
            dli_status,
            vpd_status,
        )
        plant_state = "ok" if all(s == "ok" for s in all_statuses) else "problem"

        return {
            "plant_entity_id": self.config.plant_entity_id,
            "species": self.config.species,
            "plant_state": plant_state,
            "soil_moisture": soil_moisture,
            "temperature": temperature,
            "air_humidity": air_humidity,
            "illuminance": illuminance,
            "dli": dli,
            "vapour_pressure_deficit": vpd,
            "moisture_status": moisture_status,
            "temperature_status": temperature_status,
            "illuminance_status": illuminance_status,
            "humidity_status": humidity_status,
            "dli_status": dli_status,
            "vpd_status": vpd_status,
            "battery": battery,
        }


def _import_psycopg() -> Any:
    """Import psycopg lazily so dry-run & unit tests work without DB drivers."""
    try:
        import psycopg  # type: ignore[import-not-found]
    except ModuleNotFoundError as exc:
        raise RuntimeError(
            "psycopg is required to connect to TimescaleDB. "
            'Install it with: pip install "psycopg[binary]>=3.2.0"'
        ) from exc
    return psycopg


def _normalize_utc(dt: datetime) -> datetime:
    if dt.tzinfo is None:
        return dt.replace(tzinfo=timezone.utc)
    return dt.astimezone(timezone.utc)


def _floor_to_hour(dt: datetime) -> datetime:
    dt_utc = _normalize_utc(dt)
    return dt_utc.replace(minute=0, second=0, microsecond=0)


def _iter_hourly_timestamps(start_time: datetime, end_time: datetime) -> Iterable[datetime]:
    current = _floor_to_hour(start_time)
    end_utc = _normalize_utc(end_time)
    step = timedelta(hours=1)
    while current <= end_utc:
        yield current
        current += step


def _refresh_continuous_aggregates(
    database_url: str,
    start_time: datetime,
    end_time: datetime,
) -> None:
    """Refresh hourly and daily continuous aggregates for the backfilled range."""
    psycopg = _import_psycopg()
    window_start = _floor_to_hour(start_time) - timedelta(days=1)
    window_end = _floor_to_hour(end_time) + timedelta(days=1)
    # CALL refresh_continuous_aggregate cannot run inside a transaction block
    with psycopg.connect(database_url, autocommit=True) as conn:
        with conn.cursor() as cur:
            for view_name in ("plant_metrics_hourly", "plant_metrics_daily"):
                try:
                    cur.execute(
                        f"CALL refresh_continuous_aggregate('{view_name}', %s, %s)",
                        (window_start, window_end),
                    )
                    logger.info("Refreshed continuous aggregate %s", view_name)
                except Exception as exc:  # pragma: no cover - depends on live DB state
                    logger.warning(
                        "Could not refresh continuous aggregate %s: %s",
                        view_name,
                        exc,
                    )


def backfill_sensor_data(
    start_time: datetime,
    end_time: datetime,
    *,
    database_url: str = DEFAULT_DATABASE_URL,
    sensors: Sequence[SensorConfig] = DEFAULT_SENSORS,
    seed: int | None = None,
    refresh_aggregates: bool = True,
    dry_run: bool = False,
    batch_size: int = 500,
    on_reading: Callable[[datetime, dict[str, Any]], None] | None = None,
) -> BackfillResult:
    """Backfill realistic, semi-random hourly sensor readings for a time period.

    Args:
        start_time: Inclusive start of the backfill window (UTC assumed if naive).
        end_time: Inclusive end of the backfill window (UTC assumed if naive).
        database_url: PostgreSQL/TimescaleDB connection URI.
        sensors: One or more ``SensorConfig`` definitions to simulate.
        seed: Optional random seed for deterministic/reproducible generation.
        refresh_aggregates: Refresh ``plant_metrics_hourly`` and
            ``plant_metrics_daily`` continuous aggregates after insertion.
        dry_run: When True, generates readings without writing to TimescaleDB.
        batch_size: Number of rows per DB batch insert.
        on_reading: Optional callback invoked with ``(timestamp, payload)`` for
            each generated reading.

    Returns:
        ``BackfillResult`` summarizing how many hourly rows were generated.
    """
    start_utc = _floor_to_hour(start_time)
    end_utc = _normalize_utc(end_time)
    if start_utc > end_utc:
        raise ValueError(
            f"start_time ({start_utc.isoformat()}) must be <= end_time ({end_utc.isoformat()})"
        )
    if not sensors:
        raise ValueError("At least one sensor must be configured.")

    base_rng = random.Random(seed)
    simulators = [
        PlantSensorSimulator(
            sensor,
            rng=random.Random(base_rng.randint(0, 2**32 - 1)),
        )
        for sensor in sensors
    ]

    rows_generated = 0
    last_reading: dict[str, Any] | None = None
    batch: list[dict[str, Any]] = []

    conn = None
    cur = None
    try:
        if not dry_run:
            psycopg = _import_psycopg()
            conn = psycopg.connect(database_url)
            cur = conn.cursor()

        for ts in _iter_hourly_timestamps(start_utc, end_utc):
            for sim in simulators:
                payload = sim.step(ts)
                last_reading = payload
                rows_generated += 1

                if on_reading is not None:
                    on_reading(ts, payload)

                if not dry_run:
                    batch.append({"time": ts, **payload})
                    if len(batch) >= batch_size and cur is not None and conn is not None:
                        cur.executemany(INSERT_METRIC_SQL, batch)
                        conn.commit()
                        batch.clear()

        if batch and cur is not None and conn is not None:
            cur.executemany(INSERT_METRIC_SQL, batch)
            conn.commit()
            batch.clear()
    finally:
        if cur is not None:
            cur.close()
        if conn is not None:
            conn.close()

    if not dry_run and refresh_aggregates and rows_generated > 0:
        _refresh_continuous_aggregates(database_url, start_utc, end_utc)

    logger.info(
        "Backfill complete: %d hourly readings (%s -> %s) for %d sensor(s)%s",
        rows_generated,
        start_utc.isoformat(),
        end_utc.isoformat(),
        len(sensors),
        " [dry-run]" if dry_run else "",
    )

    return BackfillResult(
        rows_generated=rows_generated,
        start_time=start_utc,
        end_time=end_utc,
        sensor_ids=tuple(s.plant_entity_id for s in sensors),
        last_reading=last_reading,
    )


def _restore_simulators_from_db(
    database_url: str,
    simulators: Sequence[PlantSensorSimulator],
) -> None:
    """Initialize each simulator from its latest stored row in ``plant_metrics``."""
    psycopg = _import_psycopg()
    with psycopg.connect(database_url) as conn:
        with conn.cursor() as cur:
            for sim in simulators:
                cur.execute(LATEST_METRIC_SQL, (sim.config.plant_entity_id,))
                row = cur.fetchone()
                if row is not None:
                    last_time, soil_moisture, _temp, _hum, dli, battery = row
                    sim.restore_state(
                        last_time=last_time,
                        soil_moisture=soil_moisture,
                        dli=dli,
                        battery=battery,
                    )
                    logger.info(
                        "Resumed %s from %s (moisture=%.1f%%, battery=%.1f%%)",
                        sim.config.plant_entity_id,
                        last_time.isoformat(),
                        sim.soil_moisture,
                        sim.battery,
                    )


def _encode_mqtt_remaining_length(length: int) -> bytes:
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


def _encode_mqtt_str(text: str) -> bytes:
    raw = text.encode("utf-8")
    return struct.pack("!H", len(raw)) + raw


def _recv_exact(sock: socket.socket, size: int) -> bytes:
    buf = bytearray()
    while len(buf) < size:
        chunk = sock.recv(size - len(buf))
        if not chunk:
            raise ConnectionError("MQTT broker closed connection unexpectedly.")
        buf.extend(chunk)
    return bytes(buf)


def publish_mqtt_messages(
    host: str,
    port: int,
    messages: Sequence[tuple[str, bytes]],
    *,
    client_id: str = "terrapulse-sensor-sim",
    qos: int = 1,
    timeout: float = 10.0,
) -> None:
    """Publish one or more MQTT 3.1.1 messages (QoS 0 or 1) over TCP."""
    with socket.create_connection((host, port), timeout=timeout) as sock:
        # CONNECT packet (MQTT 3.1.1, clean session, keepalive=60s)
        connect_body = (
            _encode_mqtt_str("MQTT")
            + bytes([4, 0x02])
            + struct.pack("!H", 60)
            + _encode_mqtt_str(client_id)
        )
        sock.sendall(
            bytes([0x10]) + _encode_mqtt_remaining_length(len(connect_body)) + connect_body
        )
        connack = _recv_exact(sock, 4)
        if connack[0] != 0x20 or connack[3] != 0x00:
            raise ConnectionError(f"MQTT CONNACK rejected connection: {connack!r}")

        for packet_id, (topic, payload) in enumerate(messages, start=1):
            pkt_id = ((packet_id - 1) % 65535) + 1
            header_byte = 0x30 | ((qos & 0x03) << 1)
            body = _encode_mqtt_str(topic)
            if qos > 0:
                body += struct.pack("!H", pkt_id)
            body += payload
            sock.sendall(bytes([header_byte]) + _encode_mqtt_remaining_length(len(body)) + body)
            if qos == 1:
                puback = _recv_exact(sock, 4)
                if puback[0] != 0x40:
                    raise ConnectionError(f"Expected MQTT PUBACK, got {puback!r}")

        # DISCONNECT
        sock.sendall(bytes([0xE0, 0x00]))


def simulate_live_sensors(
    *,
    database_url: str = DEFAULT_DATABASE_URL,
    sensors: Sequence[SensorConfig] = DEFAULT_SENSORS,
    interval_seconds: float = SECONDS_PER_HOUR,
    max_iterations: int | None = None,
    seed: int | None = None,
    resume_from_db: bool = True,
    dry_run: bool = False,
    transport: str = DEFAULT_TRANSPORT,
    mqtt_host: str = DEFAULT_MQTT_HOST,
    mqtt_port: int = DEFAULT_MQTT_PORT,
    mqtt_topic_prefix: str = DEFAULT_MQTT_TOPIC_PREFIX,
    stop_event: threading.Event | None = None,
    on_reading: Callable[[datetime, dict[str, Any]], None] | None = None,
) -> int:
    """Simulate plant sensors continuously sending readings once per hour.

    Emits an initial reading immediately, then sleeps ``interval_seconds``
    (default: ``3600.0`` seconds = 1 hour) before each subsequent reading until
    interrupted (SIGINT/SIGTERM) or ``max_iterations`` is reached.

    Supports two transports:
    - ``"db"``: writes directly to TimescaleDB (legacy/local mode).
    - ``"mqtt"``: publishes QoS 1 JSON payloads to
      ``<mqtt_topic_prefix>/<plant_entity_id>`` on ``mqtt_host:mqtt_port``.
    """
    if interval_seconds <= 0:
        raise ValueError("interval_seconds must be greater than 0.")
    if not sensors:
        raise ValueError("At least one sensor must be configured.")
    if transport not in ("db", "mqtt"):
        raise ValueError("transport must be 'db' or 'mqtt'.")

    base_rng = random.Random(seed)
    simulators = [
        PlantSensorSimulator(
            sensor,
            rng=random.Random(base_rng.randint(0, 2**32 - 1)),
        )
        for sensor in sensors
    ]

    if not dry_run and transport == "db" and resume_from_db:
        _restore_simulators_from_db(database_url, simulators)

    shutdown = stop_event or threading.Event()
    installed_handlers: list[tuple[int, Any]] = []

    if threading.current_thread() is threading.main_thread() and stop_event is None:
        def _handle_signal(signum: int, _frame: Any) -> None:
            logger.info("Received signal %d; stopping live simulation...", signum)
            shutdown.set()

        for sig in (signal.SIGINT, signal.SIGTERM):
            installed_handlers.append((sig, signal.getsignal(sig)))
            signal.signal(sig, _handle_signal)

    emitted_count = 0
    iteration = 0
    psycopg = None if (dry_run or transport != "db") else _import_psycopg()
    topic_prefix = mqtt_topic_prefix.rstrip("/")

    target_desc = (
        " [dry-run]"
        if dry_run
        else (f" via MQTT ({mqtt_host}:{mqtt_port})" if transport == "mqtt" else " via TimescaleDB")
    )
    logger.info(
        "Starting live simulation for %d sensor(s) every %.0fs%s",
        len(simulators),
        interval_seconds,
        target_desc,
    )

    try:
        while not shutdown.is_set():
            now = datetime.now(timezone.utc)
            rows: list[dict[str, Any]] = []
            mqtt_batch: list[tuple[str, bytes]] = []

            for sim in simulators:
                payload = sim.step(now)
                emitted_count += 1
                rows.append({"time": now, **payload})
                topic = f"{topic_prefix}/{sim.config.plant_entity_id}"
                mqtt_batch.append((topic, json.dumps(payload).encode("utf-8")))

                if on_reading is not None:
                    on_reading(now, payload)
                else:
                    logger.info(
                        "[%s] %s",
                        now.isoformat(),
                        json.dumps(payload),
                    )

            if not dry_run:
                if transport == "mqtt":
                    publish_mqtt_messages(mqtt_host, mqtt_port, mqtt_batch, qos=1)
                elif psycopg is not None:
                    with psycopg.connect(database_url) as conn:
                        with conn.cursor() as cur:
                            cur.executemany(INSERT_METRIC_SQL, rows)
                        conn.commit()

            iteration += 1
            if max_iterations is not None and iteration >= max_iterations:
                break

            shutdown.wait(timeout=interval_seconds)
    finally:
        for sig, prev_handler in installed_handlers:
            signal.signal(sig, prev_handler)

    logger.info("Live simulation stopped after %d emitted reading(s).", emitted_count)
    return emitted_count


def _parse_datetime(value: str) -> datetime:
    normalized = value.strip()
    if normalized.endswith("Z"):
        normalized = normalized[:-1] + "+00:00"
    dt = datetime.fromisoformat(normalized)
    return _normalize_utc(dt)


def _parse_sensor_arg(raw: str) -> SensorConfig:
    """Parse ``plant_entity_id`` or ``plant_entity_id:species`` CLI values."""
    if ":" in raw:
        entity_id, species = raw.split(":", 1)
        entity_id = entity_id.strip()
        species = species.strip() or "monstera deliciosa"
    else:
        entity_id = raw.strip()
        species = "monstera deliciosa"
    if not entity_id:
        raise argparse.ArgumentTypeError("Sensor plant_entity_id cannot be empty.")
    return SensorConfig(plant_entity_id=entity_id, species=species)


def _add_shared_args(
    parser: argparse.ArgumentParser,
    *,
    suppress_defaults: bool = False,
) -> None:
    default_db = argparse.SUPPRESS if suppress_defaults else DEFAULT_DATABASE_URL
    default_none = argparse.SUPPRESS if suppress_defaults else None
    default_false = argparse.SUPPRESS if suppress_defaults else False

    parser.add_argument(
        "--database-url",
        default=default_db,
        help="TimescaleDB connection URL (default: $DATABASE_URL or local docker-compose DB).",
    )
    parser.add_argument(
        "--sensor",
        dest="sensors",
        action="append",
        type=_parse_sensor_arg,
        default=default_none,
        help=(
            "Sensor as 'plant_entity_id:species' (repeatable). "
            "Default: 'usr_9f8a_s01:monstera deliciosa'."
        ),
    )
    parser.add_argument(
        "--seed",
        type=int,
        default=default_none,
        help="Optional random seed for reproducible output.",
    )
    parser.add_argument(
        "--dry-run",
        action="store_true",
        default=default_false,
        help="Generate readings without connecting or writing to TimescaleDB.",
    )


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        description="TerraPulse TimescaleDB hourly sensor data simulator.",
    )
    _add_shared_args(parser, suppress_defaults=False)

    subparsers = parser.add_subparsers(dest="command", required=True)

    # Subcommand 1: backfill
    backfill_parser = subparsers.add_parser(
        "backfill",
        help="Backfill realistic hourly sensor data for a selected time period.",
    )
    _add_shared_args(backfill_parser, suppress_defaults=True)
    backfill_parser.add_argument(
        "--start",
        type=_parse_datetime,
        default=None,
        help="Start timestamp in ISO-8601 format (e.g. 2026-11-01T00:00:00Z).",
    )
    backfill_parser.add_argument(
        "--end",
        type=_parse_datetime,
        default=None,
        help="End timestamp in ISO-8601 format (default: current UTC time).",
    )
    backfill_parser.add_argument(
        "--days",
        type=float,
        default=None,
        help="Shortcut: backfill this many days ending at --end (default: 7 if --start omitted).",
    )
    backfill_parser.add_argument(
        "--no-refresh",
        action="store_true",
        help="Skip refreshing TimescaleDB continuous aggregates after backfill.",
    )
    backfill_parser.add_argument(
        "--print-sample",
        type=int,
        default=3,
        help="When using --dry-run, print up to N sample JSON readings (default: 3).",
    )

    # Subcommand 2: live
    live_parser = subparsers.add_parser(
        "live",
        help="Simulate live sensor(s) sending readings once per hour.",
    )
    _add_shared_args(live_parser, suppress_defaults=True)
    live_parser.add_argument(
        "--interval",
        type=float,
        default=SECONDS_PER_HOUR,
        help="Interval between readings in seconds (default: 3600 = 1 hour).",
    )
    live_parser.add_argument(
        "--iterations",
        type=int,
        default=None,
        help="Optional maximum number of readings per sensor before exiting.",
    )
    live_parser.add_argument(
        "--no-resume",
        action="store_true",
        help="Do not resume initial moisture/battery/DLI from latest DB row.",
    )
    live_parser.add_argument(
        "--transport",
        choices=("db", "mqtt"),
        default=DEFAULT_TRANSPORT,
        help="Delivery target: 'mqtt' (publish to MQTT broker) or 'db' (direct TimescaleDB). Default: $SIMULATOR_TRANSPORT or db.",
    )
    live_parser.add_argument(
        "--mqtt-host",
        default=DEFAULT_MQTT_HOST,
        help="MQTT broker host when using --transport mqtt (default: $MQTT_HOST or localhost).",
    )
    live_parser.add_argument(
        "--mqtt-port",
        type=int,
        default=DEFAULT_MQTT_PORT,
        help="MQTT broker TCP port when using --transport mqtt (default: $MQTT_PORT or 1883).",
    )
    live_parser.add_argument(
        "--mqtt-topic-prefix",
        default=DEFAULT_MQTT_TOPIC_PREFIX,
        help="MQTT topic prefix (default: $MQTT_TOPIC_PREFIX or terrapulse/sensors).",
    )

    return parser


def main(argv: Sequence[str] | None = None) -> int:
    logging.basicConfig(
        level=logging.INFO,
        format="%(asctime)s %(levelname)s %(message)s",
    )
    parser = build_parser()
    args = parser.parse_args(argv)
    sensors = tuple(args.sensors) if args.sensors else DEFAULT_SENSORS

    if args.command == "backfill":
        end_time = args.end or datetime.now(timezone.utc)
        if args.start is not None:
            start_time = args.start
        else:
            days = args.days if args.days is not None else 7.0
            start_time = end_time - timedelta(days=days)

        printed = 0

        def _print_dry_run(ts: datetime, payload: dict[str, Any]) -> None:
            nonlocal printed
            if args.dry_run and printed < args.print_sample:
                print(json.dumps({"time": ts.isoformat(), **payload}, indent=2))
                printed += 1

        result = backfill_sensor_data(
            start_time,
            end_time,
            database_url=args.database_url,
            sensors=sensors,
            seed=args.seed,
            refresh_aggregates=not args.no_refresh,
            dry_run=args.dry_run,
            on_reading=_print_dry_run if args.dry_run else None,
        )
        print(
            f"Generated {result.rows_generated} hourly readings for "
            f"{', '.join(result.sensor_ids)} "
            f"({result.start_time.isoformat()} -> {result.end_time.isoformat()})."
        )
        return 0

    if args.command == "live":
        simulate_live_sensors(
            database_url=args.database_url,
            sensors=sensors,
            interval_seconds=args.interval,
            max_iterations=args.iterations,
            seed=args.seed,
            resume_from_db=not args.no_resume,
            dry_run=args.dry_run,
            transport=args.transport,
            mqtt_host=args.mqtt_host,
            mqtt_port=args.mqtt_port,
            mqtt_topic_prefix=args.mqtt_topic_prefix,
        )
        return 0

    parser.error(f"Unknown command: {args.command}")
    return 2


if __name__ == "__main__":
    sys.exit(main())
