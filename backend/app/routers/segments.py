import uuid
from typing import List

from fastapi import APIRouter, Depends, HTTPException, Query, status
from sqlalchemy import text
from sqlalchemy.ext.asyncio import AsyncSession

from app.database import get_session
from app.models.user import User
from app.schemas.segment import LeaderboardEntryOut, SegmentOut
from app.security import get_current_user

router = APIRouter(prefix="/segments", tags=["segments"])

MAX_LIMIT = 100


def _segment_row_to_out(row) -> SegmentOut:
    return SegmentOut(
        id=row.id,
        name=row.name,
        distance_m=row.distance_m,
        elevation_gain_m=row.elevation_gain_m,
        start_lat=row.start_lat,
        start_lng=row.start_lng,
    )


@router.get("", response_model=List[SegmentOut])
async def list_segments(
    current_user: User = Depends(get_current_user),
    session: AsyncSession = Depends(get_session),
) -> List[SegmentOut]:
    result = await session.execute(
        text(
            """
            SELECT id, name, distance_m, elevation_gain_m,
                   ST_Y(start_point) AS start_lat,
                   ST_X(start_point) AS start_lng
            FROM segments
            ORDER BY name
            """
        )
    )
    return [_segment_row_to_out(r) for r in result.all()]


@router.get("/nearby", response_model=List[SegmentOut])
async def nearby_segments(
    lat: float = Query(...),
    lng: float = Query(...),
    radius_m: float = Query(10000, gt=0),
    current_user: User = Depends(get_current_user),
    session: AsyncSession = Depends(get_session),
) -> List[SegmentOut]:
    result = await session.execute(
        text(
            """
            SELECT id, name, distance_m, elevation_gain_m,
                   ST_Y(start_point) AS start_lat,
                   ST_X(start_point) AS start_lng
            FROM segments
            WHERE ST_DWithin(
                start_point::geography,
                ST_SetSRID(ST_MakePoint(:lng, :lat), 4326)::geography,
                :radius)
            ORDER BY start_point::geography <->
                     ST_SetSRID(ST_MakePoint(:lng, :lat), 4326)::geography
            """
        ),
        {"lat": lat, "lng": lng, "radius": radius_m},
    )
    return [_segment_row_to_out(r) for r in result.all()]


@router.get("/{segment_id}/leaderboard", response_model=List[LeaderboardEntryOut])
async def segment_leaderboard(
    segment_id: uuid.UUID,
    limit: int = Query(100, ge=1),
    offset: int = Query(0, ge=0),
    current_user: User = Depends(get_current_user),
    session: AsyncSession = Depends(get_session),
) -> List[LeaderboardEntryOut]:
    limit = min(limit, MAX_LIMIT)

    exists = await session.execute(
        text("SELECT 1 FROM segments WHERE id = :sid"), {"sid": str(segment_id)}
    )
    if exists.first() is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND, detail="Segment not found"
        )

    # Best (minimum) effort per user, ranked ascending by elapsed time.
    result = await session.execute(
        text(
            """
            WITH best AS (
                SELECT DISTINCT ON (e.user_id)
                    e.user_id, e.elapsed_s, e.created_at
                FROM segment_efforts AS e
                WHERE e.segment_id = :sid
                ORDER BY e.user_id, e.elapsed_s ASC
            )
            SELECT u.display_name AS athlete_name,
                   best.user_id AS user_id,
                   best.elapsed_s AS elapsed_s,
                   best.created_at AS created_at
            FROM best
            JOIN users AS u ON u.id = best.user_id
            ORDER BY best.elapsed_s ASC
            LIMIT :limit OFFSET :offset
            """
        ),
        {"sid": str(segment_id), "limit": limit, "offset": offset},
    )
    rows = result.all()
    return [
        LeaderboardEntryOut(
            rank=offset + i + 1,
            athlete_name=row.athlete_name,
            time_seconds=row.elapsed_s,
            date=row.created_at,
            is_current_user=(row.user_id == current_user.id),
        )
        for i, row in enumerate(rows)
    ]
