from datetime import datetime

from pydantic import BaseModel, ConfigDict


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
