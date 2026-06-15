import uuid
from typing import List

from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.database import get_session
from app.models.user import User
from app.models.workout import Workout
from app.schemas.user import PersonalRecordOut, PersonalRecordsOut, ProfileOut
from app.security import get_current_user
from app.services.stats import (
    WorkoutStat,
    compute_personal_records,
    compute_totals,
)

router = APIRouter(prefix="/users", tags=["users"])


async def _load_user(user_id: uuid.UUID, session: AsyncSession) -> User:
    user = await session.get(User, user_id)
    if user is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND, detail="User not found"
        )
    return user


async def _workout_stats(user_id: uuid.UUID, session: AsyncSession) -> List[WorkoutStat]:
    result = await session.execute(
        select(
            Workout.activity_type,
            Workout.distance_m,
            Workout.duration_s,
            Workout.elevation_gain_m,
        ).where(Workout.user_id == user_id)
    )
    return [WorkoutStat(*row) for row in result.all()]


@router.get("/{user_id}/profile", response_model=ProfileOut)
async def get_profile(
    user_id: uuid.UUID,
    current_user: User = Depends(get_current_user),
    session: AsyncSession = Depends(get_session),
) -> ProfileOut:
    user = await _load_user(user_id, session)
    totals = compute_totals(await _workout_stats(user_id, session))
    return ProfileOut(
        id=user.id,
        display_name=user.display_name,
        activity_count=totals.activity_count,
        total_distance_m=totals.total_distance_m,
        total_duration_s=totals.total_duration_s,
        total_elevation_gain_m=totals.total_elevation_gain_m,
    )


@router.get("/{user_id}/prs", response_model=PersonalRecordsOut)
async def get_personal_records(
    user_id: uuid.UUID,
    current_user: User = Depends(get_current_user),
    session: AsyncSession = Depends(get_session),
) -> PersonalRecordsOut:
    await _load_user(user_id, session)
    records = compute_personal_records(await _workout_stats(user_id, session))
    return PersonalRecordsOut(
        records=[
            PersonalRecordOut(title=r.title, value=r.value, unit=r.unit, detail=r.detail)
            for r in records
        ]
    )
