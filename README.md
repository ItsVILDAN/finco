# Finco — personal finance tracker for Android

Finco tracks income and expenses. You can add transactions by hand or **import a real bank statement** (MBank, Kyrgyzstan: XLS / XLSX / PDF). The server parses the file, detects duplicates, assigns categories and ignores transfers between your own accounts. The app shows a balance, monthly charts, a category breakdown and an optional **AI spending analysis** (Google Gemini). All data lives in a local database, so the app works fully **offline**, and a WorkManager job sends a daily reminder.

**Track: Flutter (Dart 3)**, plus a small FastAPI + PostgreSQL backend.

**Why Flutter:**
- It is the stack used in class, labs and code reviews.
- Dart 3 gives sealed classes, records and null safety.
- Hot reload makes UI work fast.
- Riverpod, go_router and Drift cover every layer in the requirements with code generation and strong typing.

## Screenshots

| | Dashboard | Transactions | Analytics | Settings |
|---|---|---|---|---|
| **Light** | <img src="docs/screenshots/dashboard-light.png" width="180"> | <img src="docs/screenshots/transactions-light.png" width="180"> | <img src="docs/screenshots/analytics-light.png" width="180"> | <img src="docs/screenshots/settings-light.png" width="180"> |
| **Dark** | <img src="docs/screenshots/dashboard-dark.png" width="180"> | <img src="docs/screenshots/transactions-dark.png" width="180"> | <img src="docs/screenshots/analytics-dark.png" width="180"> | <img src="docs/screenshots/settings-dark.png" width="180"> |

Import screen, with the bank logo loaded over the network via `cached_network_image`:

<img src="docs/screenshots/import-light.png" width="180">

*Screenshots use a demo account with made-up data.*

## Features

- **Transactions:**
  - Add, edit and delete (with undo).
  - Grouped by day.
  - Search with a 300 ms debounce.
  - Filters by type, category and date range.
- **Statement import:**
  - Preview before saving.
  - Each row is marked *New*, *Already imported* or *Possible duplicate*.
  - Re-importing never duplicates rows.
- **Analytics:**
  - Balance and income/expense for a chosen period.
  - 6-month bar chart.
  - Spending by category with animated bars.
  - The *Own accounts* category is excluded from stats.
- **AI insights:** Gemini gets **only aggregated numbers**, never descriptions or names. The API key stays on the server.
- **Offline-first:** the UI reads only from Drift. Sync pushes unsynced rows and pulls changes (`updated_since`).
- **Daily reminder:**
  - Periodic WorkManager job with constraints (skipped on low battery).
  - Cancelled from Settings.
  - *Run now* shows the background result live.
- **Accessibility and look:**
  - Light and dark theme, saved across restarts.
  - Screen-reader labels.
  - Animations respect the system *reduce motion* setting.

## Architecture

```mermaid
flowchart LR
  UI["Screens (widgets)<br/>render state only"] -->|events| SH["State holders<br/>Notifier / AsyncNotifier / StreamProvider"]
  SH -->|calls| R["Repositories<br/>(injected by Riverpod providers)"]
  R --> DB[("Drift / SQLite<br/>3 tables, schema v3")]
  R --> API["FincoApi (Retrofit + Dio)<br/>typed DTOs"]
  R --> KV[("SharedPreferences")]
  DB -. "watch() streams" .-> SH
  BG["WorkManager isolate"] --> KV
  BG --> N["Local notification"]
  API --> BE["FastAPI + PostgreSQL"] --> G["Gemini (aggregates only)"]
```

Screens never contain SQL or HTTP. Every data access goes through a repository that a provider injects. Drift `watch()` streams flow up to the UI, so a database write updates every screen without a manual refresh.

```
mobile/lib/
  core/       di, router, theme, network, lifecycle, background, notifications
  data/       local (Drift tables + DB), remote (Retrofit API + DTOs), repositories
  features/   dashboard, transactions, analytics, import, assistant, settings, categories, auth
backend/app/  api/routes, models, schemas, services (importers, dedup, assistant)
```

## Setup

Requirements:
- Flutter 3.x and the Android SDK with an emulator.
- Python with [uv](https://docs.astral.sh/uv/).
- PostgreSQL.

### One click (Windows)

Run `start.bat`. It:
- starts PostgreSQL;
- opens the backend;
- boots the emulator;
- opens the app.

See [RUN.md](RUN.md) for details.

### Backend

```
cd backend
copy .env.example .env          # fill in DATABASE_URL, JWT_SECRET, GEMINI_API_KEY
uv sync
uv run alembic upgrade head
uv run uvicorn app.main:app --host 0.0.0.0 --port 8000
```

Interactive API docs are at <http://localhost:8000/docs>.

### Mobile

```
cd mobile
flutter pub get
dart run build_runner build -d
flutter run                       # debug build installs as "Finco Dev"
flutter build apk --release       # signed with android/key.properties if present
```

The emulator reaches the backend at `10.0.2.2`. For a real phone, build with:

```
--dart-define=API_BASE_URL=http://<PC-IP>:8000/api/v1
```

## API used

**My own REST API.** The full contract is in [docs/API.md](docs/API.md). The app calls it through the Retrofit interface `mobile/lib/data/remote/finco_api.dart`.

| Endpoint | Purpose |
|---|---|
| `POST /auth/register`, `/auth/login`, `/auth/refresh`, `/auth/logout`, `GET /auth/me` | Accounts, JWT access and refresh tokens |
| `GET /transactions?updated_since=`, `POST /transactions/sync`, `DELETE /transactions/{id}` | Two-way sync |
| `POST /imports/preview`, `POST /imports/{id}/confirm`, `GET /imports` | Bank statement import |
| `GET /banks`, `GET /static/banks/*.png` | Supported banks and logos (network images) |
| `POST /assistant/analyze` | AI spending analysis |

**Google Gemini API** (`gemini-3.5-flash`). Only the backend calls it, and it sends only aggregated totals.

## Requirement map

### Core requirements

| # | Requirement | Where |
|---|---|---|
| 1 | ≥ 4 screens: list, detail, form | [`dashboard_screen.dart`](mobile/lib/features/dashboard/dashboard_screen.dart), [`transactions_screen.dart`](mobile/lib/features/transactions/transactions_screen.dart) (list), [`transaction_form_screen.dart`](mobile/lib/features/transactions/transaction_form_screen.dart) (create form and detail/edit at `/transactions/:id`), [`analytics_screen.dart`](mobile/lib/features/analytics/analytics_screen.dart), [`settings_screen.dart`](mobile/lib/features/settings/settings_screen.dart), [`import_screen.dart`](mobile/lib/features/import/import_screen.dart), [`assistant_screen.dart`](mobile/lib/features/assistant/assistant_screen.dart), [`categories_screen.dart`](mobile/lib/features/categories/categories_screen.dart), [`login_screen.dart`](mobile/lib/features/auth/login_screen.dart) |
| 2 | Lazy list or grid with real data | `ListView.builder` in [`transactions_screen.dart`](mobile/lib/features/transactions/transactions_screen.dart) and `GridView.builder` in [`categories_screen.dart`](mobile/lib/features/categories/categories_screen.dart), both fed by Drift streams |
| 3 | Material 3, custom colour scheme, light and dark | [`app_theme.dart`](mobile/lib/core/theme/app_theme.dart): `ColorScheme.fromSeed` plus design tokens, and the `FincoColors` `ThemeExtension` |
| 4–5 | Animation and accessibility | `Hero` (list avatar → detail app bar) in [`transaction_tile.dart`](mobile/lib/features/transactions/widgets/transaction_tile.dart) and the form screen; `AnimatedContainer` share bars in [`analytics_widgets.dart`](mobile/lib/features/analytics/widgets/analytics_widgets.dart); staggered `AnimationController` in [`dashboard_screen.dart`](mobile/lib/features/dashboard/dashboard_screen.dart); `Semantics` labels on the balance card, amounts, avatars and logos |
| 6 | Lifecycle: rotation, background and foreground | State lives in Riverpod, so it survives rotation. `AppLifecycleListener` in [`app.dart`](mobile/lib/app.dart) forwards to [`app_lifecycle_controller.dart`](mobile/lib/core/lifecycle/app_lifecycle_controller.dart): pause pushes unsynced edits, resume reloads the background result and syncs. `initState`/`dispose` in the screens |
| 7 | State in state holders | `Notifier`s: [`transactions_filter_notifier.dart`](mobile/lib/features/transactions/application/transactions_filter_notifier.dart), [`transaction_form_notifier.dart`](mobile/lib/features/transactions/application/transaction_form_notifier.dart) (`AsyncNotifier`), [`import_notifier.dart`](mobile/lib/features/import/import_notifier.dart) (sealed `ImportState`), [`settings_controller.dart`](mobile/lib/features/settings/settings_controller.dart), [`theme_controller.dart`](mobile/lib/core/theme/theme_controller.dart) |
| 8 | Bottom navigation, route with argument, Back | [`app_router.dart`](mobile/lib/core/router/app_router.dart): `StatefulShellRoute.indexedStack` and `/transactions/:id` |
| 9 | Loading, error with retry, empty and data states | `AsyncValue.when` in the transactions, dashboard, categories and import screens; [`status_view.dart`](mobile/lib/features/transactions/widgets/status_view.dart) |
| 10 | REST via Retrofit, typed JSON | [`finco_api.dart`](mobile/lib/data/remote/finco_api.dart) (`@RestApi`) and [`dto.dart`](mobile/lib/data/remote/dto.dart) (`@JsonSerializable`) |
| 10 | Network images with placeholder and error image | `CachedNetworkImage` in [`supported_banks.dart`](mobile/lib/features/import/widgets/supported_banks.dart) |
| 11 | Repository layer and DI | [`data/repositories/`](mobile/lib/data/repositories), [`providers.dart`](mobile/lib/core/di/providers.dart), [`network_providers.dart`](mobile/lib/core/network/network_providers.dart) |
| 12 | Drift ≥ 2 tables, reactive query, key-value setting, offline | [`tables.dart`](mobile/lib/data/local/tables.dart) (3 tables), [`app_database.dart`](mobile/lib/data/local/app_database.dart) (migrations v1→v3), `watch()` in [`transaction_repository.dart`](mobile/lib/data/repositories/transaction_repository.dart); the theme is saved in `SharedPreferences` |
| 13 | WorkManager, notification, Android 13+ permission | [`background_scheduler.dart`](mobile/lib/core/background/background_scheduler.dart), [`background_tasks.dart`](mobile/lib/core/background/background_tasks.dart), [`notification_service.dart`](mobile/lib/core/notifications/notification_service.dart) (`requestNotificationsPermission`), `POST_NOTIFICATIONS` in [`AndroidManifest.xml`](mobile/android/app/src/main/AndroidManifest.xml) |

### Dart 3 language features

| Feature | Where |
|---|---|
| Sealed classes | `ImportState` in [`import_notifier.dart`](mobile/lib/features/import/import_notifier.dart) |
| Records | `MonthlySeriesArgs` in [`analytics_providers.dart`](mobile/lib/features/analytics/analytics_providers.dart); the `(token, rejected)` destructuring in [`auth_interceptor.dart`](mobile/lib/core/network/auth_interceptor.dart) |
| Extensions | `TransactionTypeX` in [`enums.dart`](mobile/lib/data/models/enums.dart) |
| Generics | `Notifier<T>`, `AsyncValue<T>`, `AsyncBody<T>` |
| Null safety | Used throughout the code |

### Extra credit

| Feature | Where |
|---|---|
| Offline-first sync | [`sync_repository.dart`](mobile/lib/data/repositories/sync_repository.dart): the UI reads only from Drift; push unsynced, pull and upsert |
| Periodic work with constraints, cancelled from Settings | [`background_scheduler.dart`](mobile/lib/core/background/background_scheduler.dart): `requiresBatteryNotLow`, `cancelByUniqueName` from the Settings switch |
| Database migration with a test | Schema v1→v2→v3; [`migration_test.dart`](mobile/test/data/local/migration_test.dart) |
| Navigation test through ≥ 3 screens | [`app_navigation_test.dart`](mobile/test/navigation/app_navigation_test.dart) taps through 6 screens of the real app |
| Signed release build with a custom name and icon | [`build.gradle.kts`](mobile/android/app/build.gradle.kts) (release `signingConfig` from the gitignored `key.properties`) and an adaptive icon from [`assets/icon`](mobile/assets/icon) |

## Tests and quality

| Check | Command | Result |
|---|---|---|
| Mobile tests (unit, widget, navigation) | `cd mobile && flutter test` | 86 passed |
| Static analysis | `flutter analyze` | No issues found |
| Backend tests | `cd backend && uv run pytest` | 48 passed |
| Backend lint | `uv run ruff check .` | All checks passed |

Unit tests use in-memory Drift and mocktail fakes; there are no real network calls. Widget tests use `ProviderScope` overrides.

## Security

- No secrets are in git:
  - `backend/.env` (database password, JWT secret, Gemini key);
  - `android/key.properties` and `*.jks`;
  - real bank statements (`samples/private/`).
- JWT tokens are stored in `flutter_secure_storage`.
- Gemini receives only aggregated numbers.
