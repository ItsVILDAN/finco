import logging
from collections.abc import AsyncIterator
from contextlib import asynccontextmanager

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from app.api.router import api_router
from app.core.config import settings
from app.db.session import engine


@asynccontextmanager
async def lifespan(_: FastAPI) -> AsyncIterator[None]:
    if settings.jwt_secret == "change-me" or len(settings.jwt_secret) < 32:
        logging.getLogger("finco").warning("JWT_SECRET is weak or default; set it in .env")
    if not settings.gemini_api_key:
        logging.getLogger("finco").info("GEMINI_API_KEY not set; AI assistant returns 503")
    yield
    await engine.dispose()


app = FastAPI(title="Finco API", version="0.1.0", lifespan=lifespan)

origins = settings.cors_origin_list
app.add_middleware(
    CORSMiddleware,
    allow_origins=origins,
    allow_credentials="*" not in origins,
    allow_methods=["*"],
    allow_headers=["*"],
)
app.include_router(api_router)


@app.get("/health")
async def health() -> dict[str, str]:
    return {"status": "ok"}
