"""Statement import: preview (parse + classify rows) and confirm (insert accepted rows)."""

import uuid
from collections import defaultdict
from datetime import datetime, time, timedelta
from typing import Any

from sqlalchemy import delete, or_, select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.config import settings
from app.core.security import utcnow
from app.models import ImportBatch, ImportPreview, Transaction
from app.services.categories import CategoryResolver
from app.services.dedup import fingerprints, normalize_description
from app.services.importers import ParsedRow, StatementParseError, get_parser

_CHUNK = 500


def _chunks(items: list[Any]) -> list[list[Any]]:
    return [items[i : i + _CHUNK] for i in range(0, len(items), _CHUNK)]


class ImportServiceError(ValueError):
    """Business error with a user-facing message and HTTP status."""

    def __init__(self, status_code: int, detail: str) -> None:
        super().__init__(detail)
        self.status_code = status_code
        self.detail = detail


async def _existing_maps(
    db: AsyncSession, user_id: uuid.UUID, external_ids: list[str], prints: list[str]
) -> tuple[dict[str, uuid.UUID], dict[str, uuid.UUID]]:
    by_ext: dict[str, uuid.UUID] = {}
    by_fp: dict[str, uuid.UUID] = {}
    for chunk in _chunks(external_ids):
        rows = await db.execute(
            select(Transaction.external_id, Transaction.id).where(
                Transaction.user_id == user_id, Transaction.external_id.in_(chunk)
            )
        )
        by_ext.update({ext: tid for ext, tid in rows if ext is not None})
    for chunk in _chunks(prints):
        rows = await db.execute(
            select(Transaction.fingerprint, Transaction.id).where(
                Transaction.user_id == user_id, Transaction.fingerprint.in_(chunk)
            )
        )
        by_fp.update({fp: tid for fp, tid in rows if fp is not None})
    return by_ext, by_fp


async def classify_rows(
    db: AsyncSession, user_id: uuid.UUID, bank: str, parsed: list[ParsedRow]
) -> list[dict[str, Any]]:
    prints = fingerprints(bank, parsed)
    external_ids = sorted({r.external_id for r in parsed if r.external_id})
    by_ext, by_fp = await _existing_maps(db, user_id, external_ids, prints)

    # Candidates for "conflict": same day + amount + currency + type.
    day_index: dict[tuple, list[tuple[uuid.UUID, str]]] = defaultdict(list)
    if parsed:
        start = datetime.combine(min(r.date for r in parsed).date(), time())
        end = datetime.combine(max(r.date for r in parsed).date(), time()) + timedelta(days=1)
        rows = await db.execute(
            select(
                Transaction.id,
                Transaction.date,
                Transaction.amount_minor,
                Transaction.currency,
                Transaction.type,
                Transaction.description,
            ).where(
                Transaction.user_id == user_id,
                Transaction.date >= start,
                Transaction.date < end,
            )
        )
        for tid, tdate, amount, ccy, ttype, desc in rows:
            day_index[(tdate.date(), amount, ccy, ttype)].append(
                (tid, normalize_description(desc or ""))
            )

    matched_ids = set(by_ext.values()) | set(by_fp.values())
    seen_ext: set[str] = set()
    result: list[dict[str, Any]] = []
    for index, (row, fp) in enumerate(zip(parsed, prints, strict=True)):
        status = "new"
        matched: uuid.UUID | None = None
        if row.external_id and row.external_id in by_ext:
            status, matched = "existing", by_ext[row.external_id]
        elif fp in by_fp:
            status, matched = "existing", by_fp[fp]
        elif row.external_id and row.external_id in seen_ext:
            status = "existing"  # duplicated id inside the same file
        else:
            desc = normalize_description(row.description)
            for tid, other_desc in day_index.get(
                (row.date.date(), row.amount_minor, row.currency, row.type), []
            ):
                if tid not in matched_ids and other_desc != desc:
                    status, matched = "conflict", tid
                    break
        if row.external_id:
            seen_ext.add(row.external_id)
        result.append(
            {
                "row_index": index,
                "date": row.date.isoformat(),
                "description": row.description,
                "amount_minor": row.amount_minor,
                "currency": row.currency,
                "type": row.type,
                "category_name": row.category,
                "external_id": row.external_id,
                "fingerprint": fp,
                "status": status,
                "matched_transaction_id": str(matched) if matched else None,
            }
        )
    return result


def summarize(rows: list[dict[str, Any]]) -> dict[str, int]:
    summary = {"new": 0, "existing": 0, "conflict": 0}
    for row in rows:
        summary[row["status"]] += 1
    return summary


async def create_preview(
    db: AsyncSession, user_id: uuid.UUID, file_name: str, content: bytes
) -> ImportPreview:
    parser = get_parser(content, file_name)
    try:
        parsed = parser.parse(content, file_name)
    except StatementParseError as exc:
        raise ImportServiceError(400, str(exc)) from exc
    if not parsed:
        raise ImportServiceError(422, "No transactions found in the statement")

    rows = await classify_rows(db, user_id, parser.bank, parsed)
    now = utcnow()
    # Opportunistic cleanup of stale previews.
    await db.execute(delete(ImportPreview).where(ImportPreview.expires_at < now))
    preview = ImportPreview(
        user_id=user_id,
        file_name=file_name,
        bank=parser.bank,
        rows=rows,
        summary=summarize(rows),
        created_at=now,
        expires_at=now + timedelta(minutes=settings.import_preview_ttl_minutes),
    )
    db.add(preview)
    await db.commit()
    return preview


async def confirm_preview(
    db: AsyncSession, user_id: uuid.UUID, preview_id: uuid.UUID, accepted: list[int]
) -> tuple[ImportBatch, list[Transaction], dict[str, int]]:
    preview = await db.scalar(
        select(ImportPreview).where(
            ImportPreview.id == preview_id, ImportPreview.user_id == user_id
        )
    )
    if preview is None or preview.expires_at < utcnow():
        raise ImportServiceError(404, "Import preview not found or expired")
    rows = preview.rows
    invalid = [i for i in accepted if i < 0 or i >= len(rows)]
    if invalid:
        raise ImportServiceError(422, f"Invalid row index: {invalid[0]}")

    summary = dict(preview.summary)
    batch = ImportBatch(
        user_id=user_id,
        file_name=preview.file_name,
        bank=preview.bank,
        new_count=summary["new"],
        existing_count=summary["existing"],
        conflict_count=summary["conflict"],
    )
    db.add(batch)
    await db.flush()

    resolver = CategoryResolver(db, user_id)
    imported: list[Transaction] = []
    for index in sorted(set(accepted)):
        row = rows[index]
        if row["status"] == "existing":
            continue  # never duplicate a known transaction
        clauses = [Transaction.fingerprint == row["fingerprint"]]
        if row["external_id"]:
            clauses.append(Transaction.external_id == row["external_id"])
        already = await db.scalar(
            select(Transaction.id).where(Transaction.user_id == user_id, or_(*clauses)).limit(1)
        )
        if already is not None:  # imported meanwhile (e.g. another preview of same file)
            continue
        category = await resolver.resolve(row.get("category_name"), row["type"])
        now = utcnow()
        tx = Transaction(
            id=uuid.uuid4(),
            user_id=user_id,
            type=row["type"],
            amount_minor=row["amount_minor"],
            currency=row["currency"],
            category_id=category.id if category else None,
            category=category,
            description=row["description"],
            date=datetime.fromisoformat(row["date"]),
            source="imported",
            external_id=row["external_id"],
            fingerprint=row["fingerprint"],
            import_batch_id=batch.id,
            created_at=now,
            updated_at=now,
        )
        try:
            async with db.begin_nested():
                db.add(tx)
                await db.flush()
        except IntegrityError:
            continue
        imported.append(tx)

    batch.imported_count = len(imported)
    await db.delete(preview)  # previews are single-use
    await db.commit()
    return batch, imported, summary
