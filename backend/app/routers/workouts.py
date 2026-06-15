import uuid
from typing import List, Optional, Sequence

from fastapi import APIRouter, Depends, HTTPException, Query, status
from sqlalchemy import func, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.database import get_session
from app.models.user import User
from app.models.workout import Workout
from app.schemas.workout import (
    RoutePointIn,
    RoutePointOut,
    WorkoutCreate,
    WorkoutDetail,
    WorkoutSummary,
)
from app.security import get_current_user
from app.services.segments import match_segments

router = APIRouter(prefix="/workouts", tags=["workouts"])

MAX_LIMIT = 100


def build_linestring_wkt(points: Sequence[RoutePointIn]) -> Optional[str]:
    """Build a WKT LINESTRING from route points (lng lat order).

    Returns None when there are fewer than 2 points, since a LineString
    requires at least 2 coordinates. Pure function for easy unit testing.
    """
    if len(points) < 2:
        return None
    coords = ", ".join(f"{p.lng} {p.lat}" for p in points)
    return f"LINESTRING({coords})"


def _points_to_json(points: Sequence[RoutePointIn]) -> List[dict]:
    return [
        {
            "lat": p.lat,
            "lng": p.lng,
            "alt": p.alt,
            "ts": p.ts.isoformat(),
            "accuracy": p.accuracy,
        }
        for p in points
    ]


def _to_detail(workout: Workout) -> WorkoutDetail:
    return WorkoutDetail(
        id=workout.id,
        activity_type=workout.activity_type,
        started_at=workout.started_at,
        ended_at=workout.ended_at,
        distance_m=workout.distance_m,
        duration_s=workout.duration_s,
        elevation_gain_m=workout.elevation_gain_m,
        elevation_loss_m=workout.elevation_loss_m,
        calories=workout.calories,
        points=[RoutePointOut(**point) for point in (workout.points or [])],
    )


@router.post("", response_model=WorkoutDetail, status_code=status.HTTP_201_CREATED)
async def create_workout(
    payload: WorkoutCreate,
    current_user: User = Depends(get_current_user),
    session: AsyncSession = Depends(get_session),
) -> WorkoutDetail:
    wkt = build_linestring_wkt(payload.points)
    route = None
    if wkt is not None:
        route = func.ST_GeomFromText(wkt, 4326)

    workout = Workout(
        user_id=current_user.id,
        activity_type=payload.activity_type,
        started_at=payload.started_at,
        ended_at=payload.ended_at,
        duration_s=payload.duration_s,
        distance_m=payload.distance_m,
        elevation_gain_m=payload.elevation_gain_m,
        elevation_loss_m=payload.elevation_loss_m,
        calories=payload.calories,
        route=route,
        points=_points_to_json(payload.points),
    )
    session.add(workout)
    await session.commit()
    await session.refresh(workout)

    # Detect which leaderboard segments this route traversed and record efforts.
    if workout.route is not None:
        await match_segments(workout, session)
        await session.commit()

    return _to_detail(workout)


@router.get("", response_model=List[WorkoutSummary])
async def list_workouts(
    limit: int = Query(20, ge=1),
    offset: int = Query(0, ge=0),
    current_user: User = Depends(get_current_user),
    session: AsyncSession = Depends(get_session),
) -> List[WorkoutSummary]:
    limit = min(limit, MAX_LIMIT)
    result = await session.execute(
        select(Workout)
        .where(Workout.user_id == current_user.id)
        .order_by(Workout.started_at.desc())
        .limit(limit)
        .offset(offset)
    )
    workouts = result.scalars().all()
    return [WorkoutSummary.model_validate(w) for w in workouts]


@router.get("/{workout_id}", response_model=WorkoutDetail)
async def get_workout(
    workout_id: uuid.UUID,
    current_user: User = Depends(get_current_user),
    session: AsyncSession = Depends(get_session),
) -> WorkoutDetail:
    result = await session.execute(
        select(Workout).where(Workout.id == workout_id)
    )
    workout = result.scalar_one_or_none()
    if workout is None or workout.user_id != current_user.id:
        # Return 404 in both cases to avoid leaking existence.
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND, detail="Workout not found"
        )
    return _to_detail(workout)
