"""Seed a handful of demo segments so leaderboards aren't empty at launch
(PRD cold-start risk mitigation). Idempotent on name: skips segments that
already exist.

Usage:
    cd backend && .venv/bin/python -m scripts.seed_segments
"""
import asyncio

from sqlalchemy import text

from app.database import get_engine

# (name, distance_m, elevation_gain_m, [(lng, lat), ...path])
SEGMENTS = [
    (
        "Riverside 5K Loop", 5000.0, 42.0,
        [(-122.4194, 37.7749), (-122.4180, 37.7760), (-122.4165, 37.7752),
         (-122.4170, 37.7740), (-122.4194, 37.7749)],
    ),
    (
        "Hilltop Climb", 2300.0, 180.0,
        [(-122.4148, 37.7599), (-122.4135, 37.7610), (-122.4120, 37.7625)],
    ),
    (
        "Bayfront Sprint", 1000.0, 8.0,
        [(-122.4177, 37.8079), (-122.4165, 37.8085), (-122.4150, 37.8090)],
    ),
]


async def main() -> None:
    engine = get_engine()
    async with engine.begin() as conn:
        for name, distance_m, gain, coords in SEGMENTS:
            exists = await conn.execute(
                text("SELECT 1 FROM segments WHERE name = :name"), {"name": name}
            )
            if exists.first() is not None:
                print(f"skip (exists): {name}")
                continue
            line = "LINESTRING(" + ", ".join(f"{lng} {lat}" for lng, lat in coords) + ")"
            start_lng, start_lat = coords[0]
            await conn.execute(
                text(
                    """
                    INSERT INTO segments
                        (id, name, distance_m, elevation_gain_m, path, start_point, created_at)
                    VALUES
                        (gen_random_uuid(), :name, :dist, :gain,
                         ST_GeomFromText(:line, 4326),
                         ST_SetSRID(ST_MakePoint(:slng, :slat), 4326), now())
                    """
                ),
                {"name": name, "dist": distance_m, "gain": gain, "line": line,
                 "slng": start_lng, "slat": start_lat},
            )
            print(f"seeded: {name}")
    await engine.dispose()
    print("Segment seeding complete.")


if __name__ == "__main__":
    asyncio.run(main())
