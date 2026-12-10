"""Thin wrapper around Gemini so the rest of the app (and tests) depend on a Protocol."""

import logging
from typing import Protocol

from app.core.config import settings

logger = logging.getLogger(__name__)


class AIClientError(RuntimeError):
    pass


class AIClient(Protocol):
    model: str

    async def generate(self, system_instruction: str, prompt: str) -> str: ...


class GeminiClient:
    def __init__(self, api_key: str, model: str) -> None:
        from google import genai

        self._client = genai.Client(api_key=api_key)
        self.model = model

    async def generate(self, system_instruction: str, prompt: str) -> str:
        from google.genai import types

        try:
            response = await self._client.aio.models.generate_content(
                model=self.model,
                contents=prompt,
                config=types.GenerateContentConfig(
                    system_instruction=system_instruction,
                    temperature=0.4,
                    max_output_tokens=2048,
                ),
            )
        except Exception as exc:
            # Log only the exception type: messages/URLs could carry request details.
            logger.warning("Gemini request failed: %s", type(exc).__name__)
            raise AIClientError("AI service request failed") from None
        text = (response.text or "").strip()
        if not text:
            raise AIClientError("AI service returned an empty response")
        return text


_client: GeminiClient | None = None


def get_ai_client() -> AIClient | None:
    """FastAPI dependency; None when GEMINI_API_KEY is not configured."""
    global _client
    if not settings.gemini_api_key:
        return None
    if _client is None:
        _client = GeminiClient(settings.gemini_api_key, settings.gemini_model)
    return _client
