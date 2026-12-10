import uuid
from datetime import datetime

from fastapi import APIRouter, Query, Response, status
from sqlalchemy import delete, select
from sqlalchemy.exc import IntegrityError

from app.api.deps import CurrentUser, DbSession
from app.core.security import utcnow
from app.models import Transaction
from app.schemas.transaction import (
    SyncRequest,
    SyncResponse,
    TransactionList,
    TransactionOut,
    to_utc,
)
from app.services.categories import CategoryResolver

router = APIRouter(prefix="/transactions", tags=["transactions"])


@router.get("", response_model=TransactionList)
async def list_transactions(
    db: DbSession,
    user: CurrentUser,
    updated_since: datetime | None = Query(default=None),
) -> TransactionList:
    server_time = utcnow()
    stmt = select(Transaction).where(Transaction.user_id == user.id)
    if updated_since is not None:
        stmt = stmt.where(Transaction.updated_at > to_utc(updated_since))
    rows = await db.scalars(stmt.order_by(Transaction.date.desc(), Transaction.id))
    return TransactionList(
        transactions=[TransactionOut.model_validate(t) for t in rows],
        server_time=server_time,
    )


@router.post("/sync", response_model=SyncResponse)
async def sync_transactions(body: SyncRequest, db: DbSession, user: CurrentUser) -> SyncResponse:
    """Upsert by id; the version with the newest `updated_at` wins.

    An id is reported in `synced_ids` when the server now holds that version or a newer
    one (in which case the client receives the newer one on its next GET).
    Ids owned by another user or violating a uniqueness rule are not reported.
    """
    resolver = CategoryResolver(db, user.id)
    synced: list[uuid.UUID] = []
    for item in body.transactions:
        existing = await db.get(Transaction, item.id)
        if existing is not None and existing.user_id != user.id:
            continue
        if existing is not None and existing.updated_at >= item.updated_at:
            synced.append(item.id)
            continue
        category = await resolver.resolve(item.category_name, item.type)
        fields = {
            "type": item.type,
            "amount_minor": item.amount_minor,
            "currency": item.currency,
            "category_id": category.id if category else None,
            "description": item.description,
            "date": item.date,
            "source": item.source,
            "external_id": item.external_id,
            "fingerprint": item.fingerprint,
            "updated_at": item.updated_at,
        }
        try:
            async with db.begin_nested():
                if existing is None:
                    db.add(Transaction(id=item.id, user_id=user.id, **fields))
                else:
                    for key, value in fields.items():
                        setattr(existing, key, value)
                await db.flush()
        except IntegrityError:
            continue
        synced.append(item.id)
    await db.commit()
    return SyncResponse(synced_ids=synced, server_time=utcnow())


@router.delete("/{transaction_id}", status_code=status.HTTP_204_NO_CONTENT)
async def delete_transaction(
    transaction_id: uuid.UUID, db: DbSession, user: CurrentUser
) -> Response:
    # Idempotent: deleting an unknown (or already deleted) id also returns 204.
    await db.execute(
        delete(Transaction).where(Transaction.id == transaction_id, Transaction.user_id == user.id)
    )
    await db.commit()
    return Response(status_code=status.HTTP_204_NO_CONTENT)
