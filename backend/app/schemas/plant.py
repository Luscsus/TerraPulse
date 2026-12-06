from datetime import date, datetime
from enum import Enum

from pydantic import BaseModel, ConfigDict, Field


class HistoryRange(str, Enum):
    """Supported history chart time windows."""

    HOURS_24 = "24h"
    DAYS_7 = "7d"
    DAYS_30 = "30d"


class LatestMetric(BaseModel):
    """Latest telemetry reading and health status for a single plant entity."""

    model_config = ConfigDict(from_attributes=True)

    plant_entity_id: str
    time: datetime
    species: str | None = None
    plant_state: str | None = None
    soil_moisture: float | None = None
    temperature: float | None = None
    air_humidity: float | None = None
    illuminance: float | None = None
    dli: float | None = None
    vapour_pressure_deficit: float | None = None
    moisture_status: str | None = None
    temperature_status: str | None = None
    illuminance_status: str | None = None
    humidity_status: str | None = None
    dli_status: str | None = None
    vpd_status: str | None = None
    battery: float | None = None


class HistoryPoint(BaseModel):
    """Single aggregated time-bucket point for 24h, 7d, or 30d history charts."""

    model_config = ConfigDict(from_attributes=True)

    bucket: datetime
    plant_entity_id: str
    species: str | None = None
    avg_soil_moisture: float | None = None
    min_soil_moisture: float | None = None
    max_soil_moisture: float | None = None
    avg_temperature: float | None = None
    min_temperature: float | None = None
    max_temperature: float | None = None
    avg_air_humidity: float | None = None
    avg_illuminance: float | None = None
    dli: float | None = None
    avg_vpd: float | None = None
    battery: float | None = None
    total_samples: int = 0
    ok_samples: int = 0


class DailyHealthStatus(BaseModel):
    """Per-day health summary derived from plant_metrics_daily."""

    model_config = ConfigDict(from_attributes=True)

    day: date
    total_samples: int
    ok_samples: int
    moisture_violation_samples: int
    health_score_percent: int
    is_healthy: bool


class StreakSummary(BaseModel):
    """Consecutive healthy-day streak and overall health assessment for a plant."""

    model_config = ConfigDict(from_attributes=True)

    plant_entity_id: str
    species: str | None = None
    current_streak: int
    longest_streak: int
    health_score_percent: int
    health_status: str
    healthy_days: int
    total_days_evaluated: int
    last_evaluated_date: date | None = None
    daily_breakdown: list[DailyHealthStatus] = Field(default_factory=list)
