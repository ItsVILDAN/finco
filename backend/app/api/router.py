from fastapi import APIRouter

from app.api.routes import assistant, auth, imports, transactions

api_router = APIRouter(prefix="/api/v1")
api_router.include_router(auth.router)
api_router.include_router(transactions.router)
api_router.include_router(imports.router)
api_router.include_router(assistant.router)
