from datetime import datetime, timedelta, timezone

import pytest

from app.routers.workouts import build_linestring_wkt
from app.schemas.workout import RoutePointIn


def _point(lat: float, lng: float, ts: datetime) -> RoutePointIn:
    return RoutePointIn(lat=lat, lng=lng, alt=10.0, ts=ts, accuracy=5.0)


# --- Pure unit tests (always run, no DB) ---------------------------------


def test_build_linestring_wkt_with_two_points():
    now = datetime(2026, 6, 15, 12, 0, 0, tzinfo=timezone.utc)
    pts = [_point(1.0, 2.0, now), _point(3.0, 4.0, now)]
    wkt = build_linestring_wkt(pts)
    # lng lat order
    assert wkt == "LINESTRING(2.0 1.0, 4.0 3.0)"


def test_build_linestring_wkt_too_few_points_is_none():
    now = datetime(2026, 6, 15, 12, 0, 0, tzinfo=timezone.utc)
    assert build_linestring_wkt([]) is None
    assert build_linestring_wkt([_point(1.0, 2.0, now)]) is None


def test_route_point_in_normalizes_ts_to_utc():
    # Naive datetime is assumed UTC and made tz-aware.
    naive = datetime(2026, 6, 15, 12, 0, 0)
    p_naive = _point(1.0, 2.0, naive)
    assert p_naive.ts.tzinfo is not None
    assert p_naive.ts == datetime(2026, 6, 15, 12, 0, 0, tzinfo=timezone.utc)

    # Offset-aware datetime is converted to UTC.
    offset = datetime(2026, 6, 15, 12, 0, 0, tzinfo=timezone(timedelta(hours=5)))
    p_offset = _point(1.0, 2.0, offset)
    assert p_offset.ts.utcoffset() == timedelta(0)
    assert p_offset.ts == datetime(2026, 6, 15, 7, 0, 0, tzinfo=timezone.utc)


# --- DB-backed integration tests (skip if TEST_DATABASE_URL unset) --------


async def _register_and_token(client, email: str) -> str:
    resp = await client.post(
        "/auth/register",
        json={"email": email, "password": "password123", "display_name": "T"},
    )
    assert resp.status_code == 201, resp.text
    return resp.json()["access_token"]


def _workout_payload(start: datetime) -> dict:
    return {
        "activity_type": "run",
        "started_at": start.isoformat(),
        "ended_at": (start + timedelta(minutes=30)).isoformat(),
        "duration_s": 1800.0,
        "distance_m": 5000.0,
        "elevation_gain_m": 50.0,
        "elevation_loss_m": 40.0,
        "calories": 300.0,
        "points": [
            {"lat": 1.0, "lng": 2.0, "alt": 10.0,
             "ts": start.isoformat(), "accuracy": 5.0},
            {"lat": 1.1, "lng": 2.1, "alt": 12.0,
             "ts": (start + timedelta(seconds=60)).isoformat(),
             "accuracy": 5.0},
            {"lat": 1.2, "lng": 2.2, "alt": 14.0,
             "ts": (start + timedelta(seconds=120)).isoformat(),
             "accuracy": 5.0},
        ],
    }


@pytest.mark.asyncio
async def test_create_workout_persists_route(client):
    token = await _register_and_token(client, "a@example.com")
    headers = {"Authorization": f"Bearer {token}"}
    start = datetime(2026, 6, 15, 8, 0, 0, tzinfo=timezone.utc)

    resp = await client.post(
        "/workouts", json=_workout_payload(start), headers=headers
    )
    assert resp.status_code == 201, resp.text
    body = resp.json()
    assert body["distance_m"] == 5000.0
    assert body["duration_s"] == 1800.0
    assert len(body["points"]) == 3
    assert body["points"][0]["lat"] == 1.0

    # Verify the route geometry persisted via ST_NPoints.
    from sqlalchemy import func, select, text  # noqa: F401

    from app.database import get_sessionmaker
    from app.models.workout import Workout

    workout_id = body["id"]
    async with get_sessionmaker()() as session:
        result = await session.execute(
            select(func.ST_NPoints(Workout.route)).where(
                Workout.id == workout_id
            )
        )
        npoints = result.scalar_one()
        assert npoints == 3


@pytest.mark.asyncio
async def test_list_workouts_newest_first_and_pagination(client):
    token = await _register_and_token(client, "b@example.com")
    headers = {"Authorization": f"Bearer {token}"}

    start1 = datetime(2026, 6, 10, 8, 0, 0, tzinfo=timezone.utc)
    start2 = datetime(2026, 6, 12, 8, 0, 0, tzinfo=timezone.utc)
    await client.post("/workouts", json=_workout_payload(start1), headers=headers)
    await client.post("/workouts", json=_workout_payload(start2), headers=headers)

    resp = await client.get("/workouts", headers=headers)
    assert resp.status_code == 200
    items = resp.json()
    assert len(items) == 2
    # newest first
    assert items[0]["started_at"].startswith("2026-06-12")

    resp = await client.get("/workouts?limit=1", headers=headers)
    assert len(resp.json()) == 1


@pytest.mark.asyncio
async def test_get_workout_detail(client):
    token = await _register_and_token(client, "c@example.com")
    headers = {"Authorization": f"Bearer {token}"}
    start = datetime(2026, 6, 15, 8, 0, 0, tzinfo=timezone.utc)
    created = await client.post(
        "/workouts", json=_workout_payload(start), headers=headers
    )
    workout_id = created.json()["id"]

    resp = await client.get(f"/workouts/{workout_id}", headers=headers)
    assert resp.status_code == 200
    body = resp.json()
    assert body["id"] == workout_id
    assert len(body["points"]) == 3
    assert body["elevation_loss_m"] == 40.0


@pytest.mark.asyncio
async def test_ownership_isolation_returns_404(client):
    token_a = await _register_and_token(client, "ua@example.com")
    headers_a = {"Authorization": f"Bearer {token_a}"}
    start = datetime(2026, 6, 15, 8, 0, 0, tzinfo=timezone.utc)
    created = await client.post(
        "/workouts", json=_workout_payload(start), headers=headers_a
    )
    workout_id = created.json()["id"]

    token_b = await _register_and_token(client, "ub@example.com")
    headers_b = {"Authorization": f"Bearer {token_b}"}
    resp = await client.get(f"/workouts/{workout_id}", headers=headers_b)
    assert resp.status_code == 404


@pytest.mark.asyncio
async def test_auth_required(client):
    resp = await client.get("/workouts")
    assert resp.status_code == 401
