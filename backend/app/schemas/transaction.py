import uuid
from datetime import UTC, datetime
from typing import Literal

from pydantic import BaseModel, ConfigDict, Field, field_validator

TxType = Literal["income", "expense"]
TxSource = Literal["manual", "imported"]


def to_naive_local(value: datetime) -> datetime:
    """Transaction dates are wall-clock times without zone; drop any offset as sent."""
    return value.replace(tzinfo=None)


def to_utc(value: datetime) -> datetime:
    if value.tzinfo is None:
        return value.replace(tzinfo=UTC)
    return value.astimezone(UTC)


class TransactionIn(BaseModel):
    id: uuid.UUID
    type: TxType
    amount_minor: int = Field(gt=0, le=10**15)
    currency: str = Field(min_length=3, max_length=3)
    category_name: str | None = Field(default=None, max_length=100)
    description: str = Field(default="", max_length=500)
    date: datetime
    source: TxSource = "manual"
    external_id: str | None = Field(default=None, max_length=128)
    fingerprint: str | None = Field(default=None, max_length=64)
    updated_at: datetime

    @field_validator("currency")
    @classmethod
    def _upper(cls, v: str) -> str:
        return v.upper()

    @field_validator("date")
    @classmethod
    def _naive(cls, v: datetime) -> datetime:
        return to_naive_local(v)

    @field_validator("updated_at")
    @classmethod
    def _utc(cls, v: datetime) -> datetime:
        return to_utc(v)

    @field_validator("category_name")
    @classmethod
    def _blank_none(cls, v: str | None) -> str | None:
        if v is None or not v.strip():
            return None
        return v.strip()


class TransactionOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    type: TxType
    amount_minor: int
    currency: str
    category_name: str | None
    description: str
    date: datetime
    source: TxSource
    external_id: str | None
    fingerprint: str | None
    updated_at: datetime


class TransactionList(BaseModel):
    transactions: list[TransactionOut]
    server_time: datetime


class SyncRequest(BaseModel):
    transactions: list[TransactionIn] = Field(max_length=5000)


class SyncResponse(BaseModel):
    synced_ids: list[uuid.UUID]
    server_time: datetime
