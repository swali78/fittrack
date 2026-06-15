from typing import Dict

from fastapi import FastAPI

app = FastAPI(title="FitTrack API")


@app.get("/health")
async def health() -> Dict[str, str]:
    return {"status": "ok"}


# Routers are registered here as later tasks add them:
# from app.routers import auth, workouts, segments, users
# app.include_router(auth.router)
# app.include_router(workouts.router)
# app.include_router(segments.router)
# app.include_router(users.router)
