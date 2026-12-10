import uuid

from fastapi import APIRouter, File, HTTPException, UploadFile, status
from sqlalchemy import select

from app.api.deps import CurrentUser, DbSession
from app.core.config import settings
from app.models import ImportBatch
from app.schemas.imports import (
    ConfirmRequest,
    ConfirmResponse,
    ImportBatchList,
    ImportBatchOut,
    ImportPreviewOut,
    ImportSummary,
    PreviewRow,
)
from app.schemas.transaction import TransactionOut
from app.services.import_service import ImportServiceError, confirm_preview, create_preview
from app.services.importers.readers import detect_format

router = APIRouter(prefix="/imports", tags=["imports"])


@router.post("/preview", response_model=ImportPreviewOut)
async def preview_import(
    db: DbSession, user: CurrentUser, file: UploadFile = File(...)
) -> ImportPreviewOut:
    max_bytes = settings.max_upload_mb * 1024 * 1024
    content = await file.read(max_bytes + 1)
    if len(content) > max_bytes:
        raise HTTPException(
            status.HTTP_413_CONTENT_TOO_LARGE, f"File is larger than {settings.max_upload_mb} MB"
        )
    file_name = (file.filename or "statement").replace("\\", "/").rsplit("/", 1)[-1][:255]
    if not content:
        raise HTTPException(status.HTTP_400_BAD_REQUEST, "The uploaded file is empty")
    if detect_format(content, file_name) is None:
        raise HTTPException(
            status.HTTP_400_BAD_REQUEST, "Unsupported file type; upload .xlsx, .xls or .pdf"
        )
    try:
        preview = await create_preview(db, user.id, file_name, content)
    except ImportServiceError as exc:
        raise HTTPException(exc.status_code, exc.detail) from None
    return ImportPreviewOut(
        preview_id=preview.id,
        file_name=preview.file_name,
        bank=preview.bank,
        rows=[PreviewRow.model_validate(r) for r in preview.rows],
        summary=ImportSummary(**preview.summary),
    )


@router.post("/{preview_id}/confirm", response_model=ConfirmResponse)
async def confirm_import(
    preview_id: uuid.UUID, body: ConfirmRequest, db: DbSession, user: CurrentUser
) -> ConfirmResponse:
    try:
        batch, imported, summary = await confirm_preview(
            db, user.id, preview_id, body.accepted_row_indexes
        )
    except ImportServiceError as exc:
        raise HTTPException(exc.status_code, exc.detail) from None
    return ConfirmResponse(
        batch_id=batch.id,
        file_name=batch.file_name,
        imported=[TransactionOut.model_validate(t) for t in imported],
        summary=ImportSummary(**summary),
    )


@router.get("", response_model=ImportBatchList)
async def list_imports(db: DbSession, user: CurrentUser) -> ImportBatchList:
    rows = await db.scalars(
        select(ImportBatch)
        .where(ImportBatch.user_id == user.id)
        .order_by(ImportBatch.imported_at.desc())
    )
    return ImportBatchList(
        batches=[
            ImportBatchOut(
                id=b.id,
                file_name=b.file_name,
                imported_at=b.imported_at,
                new_count=b.new_count,
                existing_count=b.existing_count,
                conflict_count=b.conflict_count,
            )
            for b in rows
        ]
    )
