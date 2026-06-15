import uuid
from datetime import datetime

from pydantic import BaseModel, ConfigDict


class SegmentOut(BaseModel):
    """Segment as returned to the client. start_lat/lng are derived from the
    PostGIS start_point geometry (which isn't directly serializable)."""

    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    name: str
    distance_m: float
    elevation_gain_m: float
    start_lat: float
    start_lng: float


class LeaderboardEntryOut(BaseModel):
    rank: int
    athlete_name: str
    time_seconds: float
    date: datetime
    is_current_user: bool
