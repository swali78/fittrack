# FitTrack

A Strava-style fitness tracking app — a native iOS client backed by a FastAPI service.

## Overview

FitTrack lets users record workouts, track activity segments, and review their fitness history. The project is split into two parts:

- **iOS app** (`FitTrack/`) — a SwiftUI application built with Xcode.
- **Backend** (`backend/`) — a FastAPI service with Clerk authentication and a Supabase (PostgreSQL) data layer.

## Tech Stack

| Layer    | Technology |
|----------|------------|
| iOS      | Swift, SwiftUI, Xcode |
| Backend  | Python, FastAPI |
| Auth     | Clerk |
| Database | Supabase (PostgreSQL) |
| Deploy   | Render (see `render.yaml`) |

## Project Structure

```
.
├── FitTrack/          # iOS app (SwiftUI)
│   ├── Sources/       # App, Features, Models, Networking, Services, Shared
│   └── Resources/
├── backend/           # FastAPI service
│   ├── app/
│   ├── tests/
│   └── pyproject.toml
└── render.yaml        # Render deployment blueprint
```

## Getting Started

### Backend

```bash
cd backend
cp .env.example .env        # fill in your Clerk + Supabase credentials
python -m venv .venv && source .venv/bin/activate
pip install -e .
uvicorn app.main:app --reload
```

See `backend/README.md` for more detail.

### iOS App

1. Open `FitTrack/FitTrack.xcodeproj` in Xcode.
2. Set the backend base URL in the app's networking config.
3. Build and run on a simulator or device.

## License

This project is private. All rights reserved.
