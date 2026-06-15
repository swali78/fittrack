# FitTrack Backend — Implementation Plan (PRD Phase 3)

FastAPI + PostgreSQL/PostGIS backend serving the FitTrack iOS app. Implements the 10
endpoints in PRD §7.3, JWT auth (§7.1), and server-side segment detection (§6.3).

## Tech & Conventions
- **Framework:** FastAPI (Python 3.9+ compatible), SQLAlchemy 2.0 (async), Pydantic v2.
- **DB:** PostgreSQL 16 + PostGIS. GeoAlchemy2 for geometry columns.
- **Auth:** JWT (access + refresh) via `python-jose`, password hashing via `passlib[bcrypt]`.
- **Tests:** pytest + httpx AsyncClient. Pure-logic tests always run. DB/integration tests
  run against a Postgres+PostGIS test DB when `TEST_DATABASE_URL` is set, else skipped with
  a clear marker (never silently pass).
- **Layout:** `backend/app/` package; one module per responsibility. `backend/tests/`.
- **Run from:** `backend/`.

## File Structure (target)
```
backend/
  pyproject.toml
  docker-compose.yml          # postgres+postgis for local/dev/test
  .env.example
  app/
    __init__.py
    main.py                   # FastAPI app, router registration
    config.py                 # settings (env-driven)
    database.py               # async engine, session dependency
    security.py               # password hashing, JWT encode/decode
    models/                   # SQLAlchemy models
    schemas/                  # Pydantic schemas
    routers/                  # auth, workouts, segments, users
    services/                 # segment matching (PostGIS), stats
  tests/
```

---

## Task 1 — Project scaffold & configuration
Create the `backend/` Python project foundation.
- `pyproject.toml` with deps: fastapi, uvicorn[standard], sqlalchemy[asyncio], asyncpg,
  geoalchemy2, pydantic, pydantic-settings, python-jose[cryptography], passlib[bcrypt],
  alembic; dev: pytest, pytest-asyncio, httpx.
- `app/config.py`: Pydantic `Settings` (DATABASE_URL, JWT_SECRET, JWT_ALG, token expiries),
  env-driven with sane defaults for local dev.
- `app/database.py`: async SQLAlchemy engine + `get_session` dependency + `Base`.
- `app/main.py`: FastAPI app with `/health` endpoint returning `{"status":"ok"}`.
- `docker-compose.yml`: `postgis/postgis:16-3.4` service exposing 5432.
- `.env.example` documenting all settings.
- Test: `tests/test_health.py` asserts `/health` returns 200 + correct body (no DB needed).
**Acceptance:** `pytest tests/test_health.py` passes; app imports cleanly.

## Task 2 — Auth: registration, login, JWT
Implement user accounts and JWT auth (PRD §7.3 `/auth/register`, `/auth/login`).
- `app/models/user.py`: `User` (id UUID, email unique, hashed_password, display_name,
  weight_kg nullable, created_at).
- `app/security.py`: `hash_password`, `verify_password` (bcrypt); `create_access_token`,
  `create_refresh_token`, `decode_token`; `get_current_user` dependency.
- `app/schemas/auth.py`: `RegisterRequest`, `LoginRequest`, `TokenResponse`, `UserOut`.
- `app/routers/auth.py`: `POST /auth/register` (409 on dup email), `POST /auth/login`
  (401 on bad creds) returning access+refresh tokens.
- Tests: password hash round-trips; register then login returns valid token; duplicate
  email → 409; wrong password → 401; `get_current_user` rejects bad/expired tokens.
  Pure-token tests run always; register/login DB tests guarded by `TEST_DATABASE_URL`.
**Acceptance:** auth unit tests pass; DB tests pass when test DB available.

## Task 3 — Workouts: upload, history, detail
Implement workout persistence and retrieval (PRD §7.3 `/workouts` POST/GET, `/workouts/{id}`).
- `app/models/workout.py`: `Workout` (id, user_id FK, activity_type, started_at, ended_at,
  duration_s, distance_m, elevation_gain_m, elevation_loss_m, calories, route geometry
  `LineString` (PostGIS, SRID 4326), created_at). Store GPS points as the LineString plus a
  JSON column for per-point altitude/timestamp/accuracy.
- `app/schemas/workout.py`: `WorkoutCreate` (activity_type, timestamps, metrics, points
  array of {lat,lng,alt,ts,accuracy}), `WorkoutSummary`, `WorkoutDetail`.
- `app/routers/workouts.py`: `POST /workouts` (auth required; builds geometry from points),
  `GET /workouts?limit&offset` (paginated, user's own, newest first), `GET /workouts/{id}`
  (404 if not owner/not found).
- Tests: create→fetch round-trip; pagination; ownership isolation (user A cannot read B's
  workout → 404); auth required → 401. DB-guarded.
**Acceptance:** workout tests pass with test DB; schemas validate point arrays.

## Task 4 — Segments & PostGIS matching + leaderboard
Implement segments and server-side detection (PRD §6.3, §7.3 `/segments`, `/segments/nearby`,
`/segments/{id}/leaderboard`).
- `app/models/segment.py`: `Segment` (id, name, distance_m, elevation_gain_m, path geometry
  `LineString` 4326, start_point geometry `Point`). `SegmentEffort` (id, segment_id, user_id,
  workout_id, elapsed_s, created_at).
- `app/services/segments.py`: `match_segments(workout_geom, session)` — uses PostGIS
  `ST_DWithin`/`ST_Covers` (buffer ~25m) to find segments the route traverses; estimates
  elapsed time for matched segment from the workout points; returns efforts to persist.
  Called from `POST /workouts` after save.
- `app/routers/segments.py`: `GET /segments` (list), `GET /segments/nearby?lat&lng&radius_m`
  (ST_DWithin on start_point), `GET /segments/{id}/leaderboard?limit&offset` (efforts ranked
  by elapsed_s asc, best effort per user, top 100; mark current user's row).
- Tests: `ST_DWithin` nearby query returns expected segments for a coordinate; a workout
  whose route covers a seeded segment produces a `SegmentEffort`; leaderboard ranks ascending
  and dedupes to best-per-user. DB-guarded (these are inherently PostGIS).
**Acceptance:** segment matching + leaderboard tests pass against PostGIS test DB.

## Task 5 — User profile & personal records
Implement profile + PR aggregates (PRD §7.3 `/users/{id}/profile`, `/users/{id}/prs`).
- `app/routers/users.py`: `GET /users/{id}/profile` (display_name + aggregate totals:
  activity count, total distance/time/elevation), `GET /users/{id}/prs` (computed PRs:
  longest distance, fastest avg pace among run/walk/hike, most elevation, longest duration).
- `app/services/stats.py`: pure aggregate/PR computation over a user's workouts (mirrors the
  iOS `PersonalRecords` logic so client and server agree).
- Tests: pure stats functions over fixture workouts produce correct totals + PRs (run always);
  profile/prs endpoints return correct aggregates (DB-guarded).
**Acceptance:** stats unit tests pass; endpoints return correct shape.
```
