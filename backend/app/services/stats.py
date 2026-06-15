"""Pure aggregate and personal-record computation over a user's workouts.

Mirrors the iOS `PersonalRecords`/`StatsCalculator` logic so the client and
server agree on totals and PRs. Pure functions for easy unit testing.
"""
from typing import List, NamedTuple, Optional

# Activity types that are measured by pace (min/distance) rather than speed.
PACE_ACTIVITY_TYPES = {"run", "walk", "hike"}


class WorkoutStat(NamedTuple):
    """Minimal view of a workout needed for stats, decoupled from the ORM."""

    activity_type: str
    distance_m: float
    duration_s: float
    elevation_gain_m: float


class Totals(NamedTuple):
    activity_count: int
    total_distance_m: float
    total_duration_s: float
    total_elevation_gain_m: float


class PersonalRecord(NamedTuple):
    title: str
    value: float
    unit: str
    detail: str


def compute_totals(workouts: List[WorkoutStat]) -> Totals:
    return Totals(
        activity_count=len(workouts),
        total_distance_m=sum(w.distance_m for w in workouts),
        total_duration_s=sum(w.duration_s for w in workouts),
        total_elevation_gain_m=sum(w.elevation_gain_m for w in workouts),
    )


# Minimum distance for a workout to qualify for a pace PR. Matches the iOS
# client (PersonalRecords.swift uses distance > 500 m) so client/server agree.
MIN_PACE_DISTANCE_M = 500.0


def _avg_pace_s_per_km(w: WorkoutStat) -> Optional[float]:
    if w.distance_m <= MIN_PACE_DISTANCE_M:
        return None
    return w.duration_s / (w.distance_m / 1000.0)


def compute_personal_records(workouts: List[WorkoutStat]) -> List[PersonalRecord]:
    """Compute PRs: longest distance, fastest avg pace (pace activities only),
    most elevation gain, longest duration. Skips records with no qualifying data."""
    records: List[PersonalRecord] = []
    if not workouts:
        return records

    longest = max(workouts, key=lambda w: w.distance_m)
    records.append(PersonalRecord("Longest Activity", longest.distance_m, "m", longest.activity_type))

    paced = [
        (w, _avg_pace_s_per_km(w))
        for w in workouts
        if w.activity_type in PACE_ACTIVITY_TYPES and _avg_pace_s_per_km(w) is not None
    ]
    if paced:
        fastest_w, fastest_pace = min(paced, key=lambda pair: pair[1])
        records.append(
            PersonalRecord("Fastest Pace", fastest_pace, "s/km", fastest_w.activity_type)
        )

    climber = max(workouts, key=lambda w: w.elevation_gain_m)
    if climber.elevation_gain_m > 0:
        records.append(
            PersonalRecord("Most Climbing", climber.elevation_gain_m, "m", climber.activity_type)
        )

    endurance = max(workouts, key=lambda w: w.duration_s)
    records.append(PersonalRecord("Longest Time", endurance.duration_s, "s", endurance.activity_type))

    return records
