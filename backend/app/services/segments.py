from typing import List

from sqlalchemy import text
from sqlalchemy.ext.asyncio import AsyncSession

from app.models.segment import Segment, SegmentEffort
from app.models.workout import Workout


def estimate_elapsed_seconds(
    workout_duration_s: float,
    workout_distance_m: float,
    segment_distance_m: float,
) -> float:
    """Estimate the time spent on a segment from a workout's average pace.

    This is an approximation: we assume constant pace across the workout and
    scale the workout's total moving time by the fraction of distance the
    segment represents. A more precise implementation would interpolate the
    workout's GPS timestamps at the segment's start/end points; that is a
    future refinement. Pure function for unit testing.
    """
    if workout_distance_m <= 0:
        return 0.0
    pace_s_per_m = workout_duration_s / workout_distance_m
    return pace_s_per_m * segment_distance_m


# A segment is considered "ridden/run" by a workout when the workout's route
# passes within MATCH_TOLERANCE_M of the segment path along its whole length,
# AND both the segment's start and end points are near the route. We use
# geography casts so distances are in metres regardless of the 4326 SRID.
MATCH_TOLERANCE_M = 25.0
ENDPOINT_TOLERANCE_M = 30.0


async def match_segments(workout: Workout, session: AsyncSession) -> List[SegmentEffort]:
    """Find segments traversed by a saved workout and create efforts for them.

    Returns the created (but not yet committed) SegmentEffort rows. The caller
    is responsible for committing. Only call when the workout has a route
    (>= 2 points); otherwise returns an empty list.
    """
    if workout.route is None:
        return []

    # Match where the whole segment path lies within tolerance of the route and
    # both segment endpoints are near the route (so partial overlaps don't match).
    # geography casts make ST_DWithin tolerances metres rather than degrees.
    query = text(
        """
        SELECT s.id AS segment_id, s.distance_m AS segment_distance_m
        FROM segments AS s, workouts AS w
        WHERE w.id = :workout_id
          AND ST_DWithin(s.path::geography, w.route::geography, :tol)
          AND ST_DWithin(ST_StartPoint(s.path)::geography, w.route::geography, :endtol)
          AND ST_DWithin(ST_EndPoint(s.path)::geography, w.route::geography, :endtol)
        """
    )
    result = await session.execute(
        query,
        {
            "workout_id": str(workout.id),
            "tol": MATCH_TOLERANCE_M,
            "endtol": ENDPOINT_TOLERANCE_M,
        },
    )
    rows = result.all()

    efforts: List[SegmentEffort] = []
    for row in rows:
        elapsed = estimate_elapsed_seconds(
            workout.duration_s, workout.distance_m, float(row.segment_distance_m)
        )
        effort = SegmentEffort(
            segment_id=row.segment_id,
            user_id=workout.user_id,
            workout_id=workout.id,
            elapsed_s=elapsed,
        )
        session.add(effort)
        efforts.append(effort)
    return efforts
