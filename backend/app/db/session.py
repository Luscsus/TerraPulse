from collections.abc import Generator

import psycopg
from fastapi import HTTPException, status
from psycopg.rows import dict_row

from app.core.config import settings


def get_db() -> Generator[psycopg.Connection, None, None]:
    """Yield a TimescaleDB connection using dict_row factory for FastAPI routes."""
    try:
        conn = psycopg.connect(settings.database_url, row_factory=dict_row)
    except psycopg.Error as exc:
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Database connection unavailable.",
        ) from exc

    with conn:
        yield conn
