# Finco — Finance Tracker

Personal finance tracker for Android: manual income/expense entry, bank statement import (MBank XLS/XLSX/PDF),
analytics, offline-first local storage, and an optional AI spending assistant.

**Development track:** Flutter (Dart 3)

## Structure
| Folder | What |
|---|---|
| `mobile/` | Flutter Android app (Riverpod, go_router, Drift, Dio/Retrofit, Workmanager) |
| `backend/` | FastAPI + PostgreSQL API (auth, statement parsing, sync, AI assistant) |
| `docs/` | Project description |

## Setup
### Backend
```
cd backend
copy .env.example .env      # then fill in the DB password and JWT secret
uv sync
uv run uvicorn app.main:app --reload --host 0.0.0.0
```
### Mobile
```
cd mobile
flutter pub get
dart run build_runner build -d
flutter run
```

## API used
_TBD — list endpoints here._

## Screenshots
_TBD — light and dark theme._

## Requirement map
| Requirement | Where |
|---|---|
| Screens & navigation | _TBD_ |
| State management | _TBD_ |
| Local database (Drift) | _TBD_ |
| Networking | _TBD_ |
| Preferences | _TBD_ |
| Background work & notifications | _TBD_ |
| Tests | _TBD_ |
