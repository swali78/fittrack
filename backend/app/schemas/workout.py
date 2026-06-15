import uuid
from datetime import datetime, timezone
from typing import List

from pydantic import BaseModel, ConfigDict, field_validator

ALLOWED_ACTIVITY_TYPES = {"run", "cycle", "walk", "hike"}


class RoutePointBase(BaseModel):
    lat: float
    lng: float
    alt: float = 0
    ts: datetime
    accuracy: float = 0


class RoutePointIn(RoutePointBase):
    @field_validator("ts")
    @classmethod
    def _normalize_ts(cls, value: datetime) -> datetime:
        """Normalize ts to timezone-aware UTC.

        A naive datetime is assumed to be UTC and made tz-aware; an aware
        datetime is converted to UTC. This keeps stored timestamps unambiguous.
        """
        if value.tzinfo is None:
            return value.replace(tzinfo=timezone.utc)
        return value.astimezone(timezone.utc)


class RoutePointOut(RoutePointBase):
    pass


class WorkoutCreate(BaseModel):
    activity_type: str
    started_at: datetime
    ended_at: datetime
    duration_s: float
    distance_m: float
    elevation_gain_m: float
    elevation_loss_m: float
    calories: float = 0
    points: List[RoutePointIn]

    @field_validator("activity_type")
    @classmethod
    def _validate_activity_type(cls, value: str) -> str:
        if value not in ALLOWED_ACTIVITY_TYPES:
            allowed = ", ".join(sorted(ALLOWED_ACTIVITY_TYPES))
            raise ValueError(f"activity_type must be one of: {allowed}")
        return value


class WorkoutSummary(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    activity_type: str
    started_at: datetime
    distance_m: float
    duration_s: float
    elevation_gain_m: float
    calories: float


class WorkoutDetail(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    activity_type: str
    started_at: datetime
    ended_at: datetime
    distance_m: float
    duration_s: float
    elevation_gain_m: float
    elevation_loss_m: float
    calories: float
    points: List[RoutePointOut]
