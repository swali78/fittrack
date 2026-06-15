from typing import Dict

from fastapi import FastAPI

from app.routers import segments, users, workouts

app = FastAPI(title="FitTrack API")

app.include_router(workouts.router)
app.include_router(segments.router)
app.include_router(users.router)


@app.get("/health")
async def health() -> Dict[str, str]:
    return {"status": "ok"}
