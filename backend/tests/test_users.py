"""User profile + PR tests.

Pure stats tests always run; endpoint tests are DB-guarded and skip cleanly
without TEST_DATABASE_URL.
"""
import pytest

from app.services.stats import (
    WorkoutStat,
    compute_personal_records,
    compute_totals,
)


# ---- Pure unit tests (always run) ----

def _w(activity="run", dist=1000.0, dur=300.0, gain=10.0):
    return WorkoutStat(activity_type=activity, distance_m=dist, duration_s=dur, elevation_gain_m=gain)


def test_totals_sum_correctly():
    totals = compute_totals([_w(dist=1000, dur=300, gain=10), _w(dist=2000, dur=700, gain=40)])
    assert totals.activity_count == 2
    assert totals.total_distance_m == 3000
    assert totals.total_duration_s == 1000
    assert totals.total_elevation_gain_m == 50


def test_totals_empty():
    totals = compute_totals([])
    assert totals == (0, 0, 0, 0)


def test_prs_pick_correct_records():
    workouts = [
        _w(activity="run", dist=5000, dur=1500, gain=20),   # fastest pace 300 s/km
        _w(activity="run", dist=10000, dur=3600, gain=100),  # longest dist, most climb, longest time, slower pace 360
        _w(activity="cycle", dist=20000, dur=3000, gain=5),  # cycle excluded from pace
    ]
    records = {r.title: r for r in compute_personal_records(workouts)}
    assert records["Longest Activity"].value == 20000  # the cycle is longest distance
    assert records["Most Climbing"].value == 100
    assert records["Longest Time"].value == 3600
    # Fastest pace among pace-activities only (runs): 300 s/km, not the cycle.
    assert records["Fastest Pace"].value == pytest.approx(300.0)
    assert records["Fastest Pace"].detail == "run"


def test_prs_empty_is_empty():
    assert compute_personal_records([]) == []


def test_prs_skip_climbing_when_no_elevation():
    records = {r.title for r in compute_personal_records([_w(gain=0)])}
    assert "Most Climbing" not in records


# ---- DB-guarded endpoint tests ----

from tests.helpers import auth_header


@pytest.mark.asyncio
async def test_me_auto_provisions_and_updates(client, db_app):
    headers = auth_header("clerk_stats", "Statsy")
    me = await client.get("/users/me", headers=headers)
    assert me.status_code == 200
    body = me.json()
    assert body["clerk_user_id"] == "clerk_stats"
    assert body["display_name"] == "Statsy"

    patched = await client.patch("/users/me", json={"weight_kg": 72.5}, headers=headers)
    assert patched.status_code == 200
    assert patched.json()["weight_kg"] == 72.5


@pytest.mark.asyncio
async def test_profile_and_prs_endpoints(client, db_app):
    headers = auth_header("clerk_stats2", "Statsy")
    user_id = (await client.get("/users/me", headers=headers)).json()["id"]

    for dist, dur in [(1000.0, 300.0), (2000.0, 700.0)]:
        resp = await client.post(
            "/workouts",
            json={
                "activity_type": "run", "started_at": "2025-01-01T00:00:00+00:00",
                "ended_at": "2025-01-01T00:05:00+00:00", "duration_s": dur,
                "distance_m": dist, "elevation_gain_m": 10, "elevation_loss_m": 0,
                "calories": 50, "points": [],
            },
            headers=headers,
        )
        assert resp.status_code == 201, resp.text

    profile = await client.get(f"/users/{user_id}/profile", headers=headers)
    assert profile.status_code == 200
    body = profile.json()
    assert body["activity_count"] == 2
    assert body["total_distance_m"] == 3000
    assert body["display_name"] == "Statsy"

    prs = await client.get(f"/users/{user_id}/prs", headers=headers)
    assert prs.status_code == 200
    titles = {r["title"] for r in prs.json()["records"]}
    assert "Longest Activity" in titles and "Fastest Pace" in titles


@pytest.mark.asyncio
async def test_profile_404_for_unknown_user(client, db_app):
    resp = await client.get(
        "/users/00000000-0000-0000-0000-000000000000/profile",
        headers=auth_header("clerk_ghost"),
    )
    assert resp.status_code == 404
