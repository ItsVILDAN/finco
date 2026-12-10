# Finco — Finance Tracker (Android final project)

Full spec: `docs/PROJECT_DESCRIPTION.txt`. Read it before starting a feature.

## Layout
- `mobile/` — Flutter (Dart 3) Android app. **Main deliverable.**
- `backend/` — FastAPI + PostgreSQL (supporting). Managed with `uv`.

## Required stack (course rules — do not substitute)
Material 3 · Riverpod `Notifier`/`NotifierProvider` · go_router (bottom nav, one route with a transaction-id argument)
· Dio + retrofit + json_serializable · Drift (>=2 tables, `watch()` queries, migrations)
· shared_preferences (theme) · workmanager + flutter_local_notifications (Android 13+ permission)
· flutter_test + mocktail + provider overrides.

## Architecture rules
- UI -> Notifier (state holder) -> Repository -> Drift / API. No data access in widgets.
- Offline-first: transaction list reads from Drift; it must work in airplane mode.
- Inject dependencies through Riverpod providers; never construct repositories in widgets.
- Mobile never talks to PostgreSQL or Gemini directly. Gemini key lives only in `backend/.env`.
- Import dedup: bank transaction id when present, else fingerprint; re-import must never delete/replace unrelated rows.
- Send only aggregated stats to Gemini — no names, account numbers, or raw statement rows.

## Commands
mobile:  `flutter pub get` · `dart run build_runner build -d` · `flutter analyze` · `flutter test` · `flutter run` · `flutter build apk --release`
backend: `uv run uvicorn app.main:app --reload --host 0.0.0.0` · `uv run pytest` · `uv run ruff check .`
Emulator reaches the host backend at `http://10.0.2.2:8000`.

## Toolchain notes (this machine)
- compileSdk set to 37 in `mobile/android/app/build.gradle.kts` (flutter_local_notifications requires it). NDK 28.2 installed via sdkmanager.
- Core library desugaring enabled (needed by flutter_local_notifications).

## Grading requirements to keep in mind
>=5 unit tests, >=3 UI tests, `flutter analyze` clean, >=15 meaningful commits over >=2 weeks,
README with screenshots (light + dark) and a requirement -> file map.
