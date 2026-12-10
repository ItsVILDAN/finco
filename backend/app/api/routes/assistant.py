from typing import Annotated

from fastapi import APIRouter, Depends, HTTPException, status

from app.api.deps import CurrentUser, DbSession
from app.schemas.assistant import AnalyzeRequest, AnalyzeResponse
from app.services.ai_client import AIClient, AIClientError, get_ai_client
from app.services.assistant import analyze

router = APIRouter(prefix="/assistant", tags=["assistant"])


@router.post("/analyze", response_model=AnalyzeResponse)
async def analyze_spending(
    body: AnalyzeRequest,
    db: DbSession,
    user: CurrentUser,
    client: Annotated[AIClient | None, Depends(get_ai_client)],
) -> AnalyzeResponse:
    if client is None:
        raise HTTPException(status.HTTP_503_SERVICE_UNAVAILABLE, "AI assistant is not configured")
    try:
        summary, cached, generated_at = await analyze(
            db, client, user.id, body.from_, body.to, body.question, body.force_refresh
        )
    except AIClientError:
        raise HTTPException(
            status.HTTP_502_BAD_GATEWAY, "AI service is temporarily unavailable"
        ) from None
    return AnalyzeResponse(summary=summary, cached=cached, generated_at=generated_at)
