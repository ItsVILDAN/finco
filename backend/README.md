# Finco backend

FastAPI + PostgreSQL REST API for the Finco Android app. The REST contract lives in
[`../docs/API.md`](../docs/API.md); everything is served under `/api/v1` (`/health` at root).

## Setup

Requirements: [uv](https://docs.astral.sh/uv/), PostgreSQL 15+.

```bash
cd backend
uv sync                                   # creates .venv with Python 3.14 + deps

# 1. Create the database (either one)
createdb -U postgres finco
# psql -U postgres -c "CREATE DATABASE finco;"

# 2. Configure
cp .env.example .env                      # then edit DATABASE_URL, JWT_SECRET, GEMINI_API_KEY

# 3. Create / upgrade the schema (Alembic - tables are NOT created on startup)
uv run alembic upgrade head

# 4. Run
uv run uvicorn app.main:app --reload --host 0.0.0.0 --port 8000
```

API docs: http://localhost:8000/docs. The Android emulator reaches the server at
`http://10.0.2.2:8000/api/v1`.

### Settings (`.env`)

| Variable | Default | Notes |
|---|---|---|
| `DATABASE_URL` | `postgresql+asyncpg://postgres:postgres@localhost:5432/finco` | must use the `asyncpg` driver |
| `JWT_SECRET` | `change-me` | use >= 32 random chars |
| `ACCESS_TOKEN_MINUTES` / `REFRESH_TOKEN_DAYS` | 15 / 30 | |
| `GEMINI_API_KEY` | empty | empty -> `/assistant/analyze` returns 503; never logged |
| `GEMINI_MODEL` | `gemini-2.5-flash` | |
| `MAX_UPLOAD_MB` | 10 | statement upload limit |
| `IMPORT_PREVIEW_TTL_MINUTES` | 1440 | how long a preview can be confirmed |
| `CORS_ORIGINS` | `*` | comma-separated list |

## Development

```bash
uv run pytest            # tests use in-memory SQLite (aiosqlite) and a fake Gemini client
uv run ruff check .
uv run alembic revision --autogenerate -m "describe change"   # after changing models
uv run python -m tests.fixtures.make_fixtures                 # regenerate synthetic statements
```

## Layout

```
app/
  main.py                 FastAPI app, CORS, /health
  core/config.py          Settings (pydantic-settings, reads .env)
  core/security.py        argon2 hashing, JWT access tokens, opaque refresh tokens
  db/                     async engine/session, declarative Base, UTC datetime type
  models/                 users, refresh_tokens, categories, transactions,
                          import_batches, import_previews, ai_cache
  schemas/                request/response models (match docs/API.md)
  api/routes/             auth, transactions, imports, assistant
  services/
    categories.py         default categories + name matching
    dedup.py              import fingerprints
    import_service.py     preview (parse + classify) and confirm
    importers/            statement parsers (MBank)
    assistant.py          aggregation + caching for the AI assistant
    ai_client.py          Gemini wrapper (google-genai)
alembic/                  migrations (async env)
tests/                    pytest suite + fixtures/make_fixtures.py
```

## Design notes

**Auth.** Passwords are hashed with argon2id. Access tokens are HS256 JWTs (15 min).
Refresh tokens are random opaque strings; only their SHA-256 is stored. `/auth/refresh`
revokes the presented token and issues a new pair (rotation); `/auth/logout` revokes it.
Every query is filtered by the authenticated user's id. Registration seeds the default
categories (Food, Transport, Shopping, Bills, Health, Entertainment, Transfers, Other,
Salary, Gifts, Other income).

**Sync.** `POST /transactions/sync` upserts by id; the incoming row is applied only if
its `updated_at` is newer than the stored one. Ids whose stored version is already newer
are still returned in `synced_ids` (the client gets the newer version on its next
`GET /transactions?updated_since=`). `category_name` is matched case-insensitively against
the user's categories; unknown names are created. `DELETE` is idempotent (204 even if the id
is unknown).

**Statement import.** `services/importers/` contains a parser interface
(`StatementParser`), file readers (openpyxl for .xlsx, xlrd for .xls, pdfplumber tables
for .pdf) and a generic, header-driven `RowNormalizer`. It locates the header row by
matching column names (Russian/Kyrgyz/English), supports separate debit/credit columns or
a single signed amount (+ optional direction column), dates like `dd.MM.yyyy[ HH:mm[:ss]]`
and ISO, amounts like `1 234,56` / `1,234.56` / `(320.00)`, and skips balance/total and
customer-info rows. All MBank-specific knowledge is in
**`services/importers/mbank_config.py`**.

**Dedup.** A row is `existing` if its bank id (`external_id`) or its fingerprint is
already stored for the user; `conflict` if the user has a transaction on the same day with
the same amount, currency and type but a different description; otherwise `new`.
Fingerprint = sha256(bank, date to the minute, signed amount_minor, currency, normalized
description, occurrence index of that identical tuple within the file). Confirming inserts
only accepted non-existing rows, records an import batch and never deletes or updates
existing transactions, so overlapping statements (Nov-Jan then Dec-Feb) only add the
missing months.

**AI assistant.** The server aggregates the user's transactions in the range (monthly
income/expense, per-category totals and shares, month-over-month changes, the top
category changes, the 5 largest expense amounts without descriptions) and sends only that
JSON to Gemini. Results are cached in `ai_cache` keyed by
(user, from, to, question, hash of the aggregates); `force_refresh` bypasses the cache.

## When a real MBank statement is available

1. Run it through the parser:
   `uv run python -c "from pathlib import Path; from app.services.importers import MBankParser; [print(r) for r in MBankParser().parse(Path('FILE').read_bytes(), 'FILE')]"`
2. Adjust `app/services/importers/mbank_config.py` only: header aliases, date formats,
   summary-row prefixes, direction markers, default currency.
3. Decide whether the file has a real bank transaction id column; if so make sure it maps
   to `external_id` (better dedup than fingerprints).
4. For PDFs: if `pdfplumber` does not detect tables, tune `page.extract_tables()` settings
   in `readers.py` (e.g. text-based strategies).
5. Add an anonymised sample to `tests/fixtures/` (or extend `make_fixtures.py` to mimic it)
   and a parser test.
