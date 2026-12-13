import uuid
from datetime import datetime
from typing import Literal

from pydantic import BaseModel, Field

from app.schemas.transaction import TransactionOut, TxType

RowStatus = Literal["new", "existing", "conflict"]


class PreviewRow(BaseModel):
    row_index: int
    date: datetime
    description: str
    amount_minor: int
    currency: str
    type: TxType
    category_name: str | None = None
    external_id: str | None
    fingerprint: str
    status: RowStatus
    matched_transaction_id: uuid.UUID | None


class ImportSummary(BaseModel):
    new: int
    existing: int
    conflict: int


class ImportPreviewOut(BaseModel):
    preview_id: uuid.UUID
    file_name: str
    bank: str
    rows: list[PreviewRow]
    summary: ImportSummary


class ConfirmRequest(BaseModel):
    accepted_row_indexes: list[int] = Field(max_length=20000)


class ConfirmResponse(BaseModel):
    batch_id: uuid.UUID
    file_name: str
    imported: list[TransactionOut]
    summary: ImportSummary


class ImportBatchOut(BaseModel):
    id: uuid.UUID
    file_name: str
    imported_at: datetime
    new_count: int
    existing_count: int
    conflict_count: int


class ImportBatchList(BaseModel):
    batches: list[ImportBatchOut]
