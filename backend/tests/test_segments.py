"""Segment tests.

Pure unit tests (elapsed-time estimation) always run. The endpoint/matching
tests are DB-guarded via the conftest `client` fixture and skip cleanly when
TEST_DATABASE_URL is unset (they never touch a real database).
"""
from datetime import datetime, timezone

import pytest

from app.services.segments import estimate_elapsed_seconds


# ---- Pure unit tests (always run) ----

def test_estimate_elapsed_scales_by_distance_fraction():
    # 1000 m in 300 s -> 0.3 s/m; a 500 m segment -> 150 s.
    assert estimate_elapsed_seconds(300.0, 1000.0, 500.0) == pytest.approx(150.0)


def test_estimate_elapsed_zero_distance_is_safe():
    assert estimate_elapsed_seconds(300.0, 0.0, 500.0) == 0.0


# ---- DB-guarded integration tests ----

async def _register(client, email):
    resp = await client.post(
        "/auth/register",
        json={"email": email, "password": "password123", "display_name": email.split("@")[0]},
    )
    assert resp.status_code == 201, resp.text
    return resp.json()["access_token"]


def _auth(token):
    return {"Authorization": f"Bearer {token}"}


async def _seed_segment(session, name, coords, distance_m=1000.0, gain=10.0):
    """Insert a segment with a LINESTRING path and POINT start. coords = [(lng,lat),...]."""
    from sqlalchemy import text

    line = "LINESTRING(" + ", ".join(f"{lng} {lat}" for lng, lat in coords) + ")"
    start_lng, start_lat = coords[0]
    result = await session.execute(
        text(
            """
            INSERT INTO segments (id, name, distance_m, elevation_gain_m, path, start_point, created_at)
            VALUES (gen_random_uuid(), :name, :dist, :gain,
                    ST_GeomFromText(:line, 4326),
                    ST_SetSRID(ST_MakePoint(:slng, :slat), 4326), now())
            RETURNING id
            """
        ),
        {"name": name, "dist": distance_m, "gain": gain, "line": line,
         "slng": start_lng, "slat": start_lat},
    )
    seg_id = result.scalar_one()
    await session.commit()
    return seg_id


async def _get_session(db_app):
    from app.database import get_sessionmaker

    return get_sessionmaker()()


@pytest.mark.asyncio
async def test_nearby_returns_close_segment_and_orders_by_distance(client, db_app):
    async with await _get_session(db_app) as session:
        # Two segments: one near (0,0), one far (10,10).
        await _seed_segment(session, "Near", [(0.0, 0.0), (0.001, 0.0)])
        await _seed_segment(session, "Far", [(10.0, 10.0), (10.001, 10.0)])

    token = await _register(client, "near@test.com")
    resp = await client.get(
        "/segments/nearby", params={"lat": 0.0, "lng": 0.0, "radius_m": 5000},
        headers=_auth(token),
    )
    assert resp.status_code == 200
    names = [s["name"] for s in resp.json()]
    assert "Near" in names and "Far" not in names

    far = await client.get(
        "/segments/nearby", params={"lat": 50.0, "lng": 50.0, "radius_m": 1000},
        headers=_auth(token),
    )
    assert far.status_code == 200 and far.json() == []


@pytest.mark.asyncio
async def test_workout_covering_segment_creates_effort(client, db_app):
    from sqlalchemy import text

    async with await _get_session(db_app) as session:
        seg_id = await _seed_segment(session, "Match Me", [(0.0, 0.0), (0.0005, 0.0), (0.001, 0.0)])

    token = await _register(client, "matcher@test.com")
    # Workout route follows the same line -> should match.
    points = [
        {"lat": 0.0, "lng": 0.0, "alt": 0, "ts": "2025-01-01T00:00:00+00:00", "accuracy": 5},
        {"lat": 0.0, "lng": 0.0005, "alt": 0, "ts": "2025-01-01T00:02:00+00:00", "accuracy": 5},
        {"lat": 0.0, "lng": 0.001, "alt": 0, "ts": "2025-01-01T00:04:00+00:00", "accuracy": 5},
    ]
    resp = await client.post(
        "/workouts",
        json={
            "activity_type": "run", "started_at": "2025-01-01T00:00:00+00:00",
            "ended_at": "2025-01-01T00:04:00+00:00", "duration_s": 240,
            "distance_m": 111.0, "elevation_gain_m": 0, "elevation_loss_m": 0,
            "calories": 50, "points": points,
        },
        headers=_auth(token),
    )
    assert resp.status_code == 201, resp.text

    async with await _get_session(db_app) as session:
        count = await session.execute(
            text("SELECT count(*) FROM segment_efforts WHERE segment_id = :sid"),
            {"sid": str(seg_id)},
        )
        assert count.scalar_one() == 1


@pytest.mark.asyncio
async def test_workout_not_covering_segment_creates_no_effort(client, db_app):
    from sqlalchemy import text

    async with await _get_session(db_app) as session:
        seg_id = await _seed_segment(session, "Elsewhere", [(20.0, 20.0), (20.001, 20.0)])

    token = await _register(client, "nomatch@test.com")
    points = [
        {"lat": 0.0, "lng": 0.0, "alt": 0, "ts": "2025-01-01T00:00:00+00:00", "accuracy": 5},
        {"lat": 0.0, "lng": 0.001, "alt": 0, "ts": "2025-01-01T00:02:00+00:00", "accuracy": 5},
    ]
    resp = await client.post(
        "/workouts",
        json={
            "activity_type": "run", "started_at": "2025-01-01T00:00:00+00:00",
            "ended_at": "2025-01-01T00:02:00+00:00", "duration_s": 120,
            "distance_m": 111.0, "elevation_gain_m": 0, "elevation_loss_m": 0,
            "calories": 25, "points": points,
        },
        headers=_auth(token),
    )
    assert resp.status_code == 201

    async with await _get_session(db_app) as session:
        count = await session.execute(
            text("SELECT count(*) FROM segment_efforts WHERE segment_id = :sid"),
            {"sid": str(seg_id)},
        )
        assert count.scalar_one() == 0


@pytest.mark.asyncio
async def test_leaderboard_ranks_best_per_user(client, db_app):
    from sqlalchemy import text

    async with await _get_session(db_app) as session:
        seg_id = await _seed_segment(session, "Board", [(0.0, 0.0), (0.001, 0.0)])
        # Seed users + efforts directly.
        await session.execute(
            text(
                """
                INSERT INTO users (id, email, hashed_password, display_name, created_at)
                VALUES (:a, 'a@t.com', 'x', 'Alice', now()),
                       (:b, 'b@t.com', 'x', 'Bob', now())
                """
            ),
            {"a": "11111111-1111-1111-1111-111111111111",
             "b": "22222222-2222-2222-2222-222222222222"},
        )
        # Need a workout per effort (FK). Insert minimal workouts.
        await session.execute(
            text(
                """
                INSERT INTO workouts (id, user_id, activity_type, started_at, ended_at,
                    duration_s, distance_m, elevation_gain_m, elevation_loss_m, calories, points, created_at)
                VALUES (:w1, :a, 'run', now(), now(), 1,1,0,0,0,'[]'::jsonb, now()),
                       (:w2, :a, 'run', now(), now(), 1,1,0,0,0,'[]'::jsonb, now()),
                       (:w3, :b, 'run', now(), now(), 1,1,0,0,0,'[]'::jsonb, now())
                """
            ),
            {"w1": "aaaaaaaa-0000-0000-0000-000000000001",
             "w2": "aaaaaaaa-0000-0000-0000-000000000002",
             "w3": "bbbbbbbb-0000-0000-0000-000000000001",
             "a": "11111111-1111-1111-1111-111111111111",
             "b": "22222222-2222-2222-2222-222222222222"},
        )
        await session.execute(
            text(
                """
                INSERT INTO segment_efforts (id, segment_id, user_id, workout_id, elapsed_s, created_at)
                VALUES (gen_random_uuid(), :sid, :a, :w1, 200, now()),
                       (gen_random_uuid(), :sid, :a, :w2, 150, now()),
                       (gen_random_uuid(), :sid, :b, :w3, 180, now())
                """
            ),
            {"sid": str(seg_id),
             "a": "11111111-1111-1111-1111-111111111111",
             "b": "22222222-2222-2222-2222-222222222222",
             "w1": "aaaaaaaa-0000-0000-0000-000000000001",
             "w2": "aaaaaaaa-0000-0000-0000-000000000002",
             "w3": "bbbbbbbb-0000-0000-0000-000000000001"},
        )
        await session.commit()

    token = await _register(client, "viewer@test.com")
    resp = await client.get(f"/segments/{seg_id}/leaderboard", headers=_auth(token))
    assert resp.status_code == 200
    board = resp.json()
    # Best-per-user: Alice 150 (deduped from 200), Bob 180. Ranked ascending.
    assert [e["athlete_name"] for e in board] == ["Alice", "Bob"]
    assert [e["time_seconds"] for e in board] == [150.0, 180.0]
    assert [e["rank"] for e in board] == [1, 2]
    assert all(e["is_current_user"] is False for e in board)


@pytest.mark.asyncio
async def test_leaderboard_404_for_unknown_segment(client, db_app):
    token = await _register(client, "missing@test.com")
    resp = await client.get(
        "/segments/00000000-0000-0000-0000-000000000000/leaderboard",
        headers=_auth(token),
    )
    assert resp.status_code == 404
