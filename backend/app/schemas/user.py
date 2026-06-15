import uuid
from typing import List, Optional

from pydantic import BaseModel


class ProfileOut(BaseModel):
    id: uuid.UUID
    display_name: str
    activity_count: int
    total_distance_m: float
    total_duration_s: float
    total_elevation_gain_m: float


class MeOut(BaseModel):
    id: uuid.UUID
    clerk_user_id: str
    display_name: str
    weight_kg: Optional[float] = None


class MeUpdate(BaseModel):
    display_name: Optional[str] = None
    weight_kg: Optional[float] = None


class PersonalRecordOut(BaseModel):
    title: str
    value: float
    unit: str
    detail: str


class PersonalRecordsOut(BaseModel):
    records: List[PersonalRecordOut]
