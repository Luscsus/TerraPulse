from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from app.api.routes.plants import router as plants_router
from app.core.config import settings

app = FastAPI(
    title=settings.app_name,
    version="0.1.0",
    description="REST API for TerraPulse smart plant telemetry (TimescaleDB)",
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=settings.cors_origins,
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

app.include_router(plants_router)


@app.get("/health", tags=["Health"])
def health_check() -> dict[str, str]:
    """Return service health status."""
    return {"status": "ok", "service": "terrapulse-api"}
