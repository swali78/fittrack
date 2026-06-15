# FitTrack Backend

FastAPI + PostgreSQL/PostGIS backend for the FitTrack iOS app. Implements auth,
workout upload/history, segment leaderboards with server-side PostGIS matching,
and user profile/PR aggregates (PRD Phase 3).

## Stack
- FastAPI, SQLAlchemy 2.0 (async), Pydantic v2
- PostgreSQL 16 + PostGIS (GeoAlchemy2 geometry columns)
- JWT auth (python-jose) + bcrypt (passlib)

## Setup

```bash
cd backend
python3 -m venv .venv
.venv/bin/pip install -e ".[dev]"
cp .env.example .env   # then edit .env with your real values
```

### Environment (`.env`, gitignored)
| Var | Purpose |
|-----|---------|
| `DATABASE_URL` | `postgresql+asyncpg://USER:PASS@HOST:5432/db?ssl=require` (Supabase: scheme must be `+asyncpg`) |
| `JWT_SECRET` | Strong random value in production |
| `JWT_ALGORITHM` | `HS256` |
| `ACCESS_TOKEN_EXPIRE_MINUTES` | default 30 |
| `REFRESH_TOKEN_EXPIRE_DAYS` | default 14 |

On Supabase, enable PostGIS once in the SQL editor: `create extension if not exists postgis;`

## Provision the schema

No alembic yet (see Known gaps). Create tables + enable PostGIS with:

```bash
cd backend && .venv/bin/python -m scripts.init_db
```

## Run

```bash
cd backend && .venv/bin/uvicorn app.main:app --reload
# Health check: GET http://127.0.0.1:8000/health -> {"status":"ok"}
# Interactive docs: http://127.0.0.1:8000/docs
```

## Tests

```bash
cd backend && .venv/bin/pytest -q
```

Pure-logic tests (security, WKT building, stats/PRs) always run. Integration tests
that need Postgres+PostGIS are **DB-guarded**: they skip unless `TEST_DATABASE_URL`
is set. To run the full suite against a throwaway PostGIS DB:

```bash
# Local docker (recommended — never point this at production data):
docker compose up -d            # starts postgis/postgis:16-3.4 on :5432
TEST_DATABASE_URL="postgresql+asyncpg://postgres:postgres@localhost:5432/postgres" \
  .venv/bin/pytest -q
```

The DB-guard fixture creates and DROPS all tables, so `TEST_DATABASE_URL` must
point at a disposable database, never your real Supabase.

## Endpoints (PRD §7.3)
| Method | Path | Notes |
|--------|------|-------|
| POST | `/auth/register` | 409 on duplicate email |
| POST | `/auth/login` | 401 on bad creds |
| POST | `/workouts` | upload GPS array + metadata; runs segment matching |
| GET | `/workouts` | paginated history (own) |
| GET | `/workouts/{id}` | detail; 404 if not owner |
| GET | `/segments` | list |
| GET | `/segments/nearby` | `?lat&lng&radius_m` (PostGIS ST_DWithin) |
| GET | `/segments/{id}/leaderboard` | best-per-user, ranked |
| GET | `/users/{id}/profile` | aggregate totals |
| GET | `/users/{id}/prs` | personal records |

## Known gaps / follow-ups
1. **Migrations:** no alembic yet; `scripts/init_db.py` is the stop-gap. Add alembic before production so schema changes are versioned.
2. **Integration coverage:** DB/PostGIS tests are unverified-by-execution in CI without a Postgres+PostGIS instance. Run the DB suite (above) before release.
3. **Segment seeding:** segments must be inserted (admin tool/seed script) before leaderboards are meaningful (PRD open question — Phase 3).
4. **Auth hardening:** `JWT_SECRET` must be overridden in production; consider refresh-token rotation/revocation.
