# Finco REST API contract (v1)

Base URL: `/api/v1`. JSON uses snake_case. Auth: `Authorization: Bearer <access_token>` on everything except register/login/refresh and `/health`.
Android emulator reaches the dev server at `http://10.0.2.2:8000/api/v1`.

Errors: `{"detail": "<message>"}` with a 4xx/5xx status.

## Auth
| Method | Path | Body | Response |
|---|---|---|---|
| POST | /auth/register | `{email, password}` (password >= 8 chars) | 201 `{id, email}` |
| POST | /auth/login | `{email, password}` | `TokenPair` |
| POST | /auth/refresh | `{refresh_token}` | `TokenPair` (refresh token is rotated; old one invalidated) |
| POST | /auth/logout | `{refresh_token}` | 204 |
| GET | /auth/me | – | `{id, email}` |

`TokenPair = {access_token, refresh_token, token_type: "bearer", expires_in: <seconds>}` — access 15 min, refresh 30 days.

## Transaction object
```json
{
  "id": "uuid (client-generated for manual, server-generated for imports)",
  "type": "income | expense",
  "amount_minor": 12345,          // positive integer, minor units (1/100)
  "currency": "KGS",
  "category_name": "Food | null",
  "description": "string",
  "date": "2026-11-03T14:22:00",
  "source": "manual | imported",
  "external_id": "bank id or null",
  "fingerprint": "sha256 hex or null",
  "updated_at": "2026-11-03T14:22:00Z"
}
```

## Transactions / sync
| Method | Path | Body / query | Response |
|---|---|---|---|
| GET | /transactions | `?updated_since=ISO` (optional) | `{transactions: [Transaction], server_time}` |
| POST | /transactions/sync | `{transactions: [Transaction]}` — upsert by id, last `updated_at` wins | `{synced_ids: [id], server_time}` |
| DELETE | /transactions/{id} | – | 204 |

## Supported banks (public)
| Method | Path | Body | Response |
|---|---|---|---|
| GET | /banks | – | `[{id, name, country, formats: [str], logo_url}]` |
| GET | /static/banks/{file}.png | – | PNG logo (loaded by the app with `cached_network_image`) |

`logo_url` is absolute and built from the host the client called (e.g. `http://10.0.2.2:8000/static/banks/mbank.png`).

## Statement import (MBank first)
| Method | Path | Body | Response |
|---|---|---|---|
| POST | /imports/preview | multipart `file` (.xls/.xlsx/.pdf) | `ImportPreview` |
| POST | /imports/{preview_id}/confirm | `{accepted_row_indexes: [int]}` | `{batch_id, file_name, imported: [Transaction], summary}` |
| GET | /imports | – | `{batches: [{id, file_name, imported_at, new_count, existing_count, conflict_count}]}` |

```json
ImportPreview = {
  "preview_id": "uuid", "file_name": "statement.xlsx", "bank": "mbank",
  "rows": [{
    "row_index": 0, "date": "...", "description": "...", "amount_minor": 50000,
    "currency": "KGS", "type": "expense", "category_name": "Food", "external_id": null, "fingerprint": "...",
    "status": "new | existing | conflict", "matched_transaction_id": null
  }],
  "summary": {"new": 10, "existing": 4, "conflict": 1}
}
```
- `existing` = same `external_id`, or same fingerprint → skipped, never duplicated.
- `conflict` = same date + amount + currency but different description → user decides.
- Only `new` rows are pre-selected by the app; the user may also accept `conflict` rows.
- Re-importing overlapping periods never deletes or replaces existing rows.

## AI assistant
| Method | Path | Body | Response |
|---|---|---|---|
| POST | /assistant/analyze | `{from: "YYYY-MM-DD", to: "YYYY-MM-DD", question: "optional", force_refresh: false}` | `{summary: "markdown text", cached: bool, generated_at}` |

Server aggregates the user's synced transactions (monthly totals, per-category totals, top changes) and sends **only aggregates** to Gemini. Results are cached per (user, from, to, question, data-hash).
