from fastapi import APIRouter, Request
from pydantic import BaseModel

router = APIRouter(prefix="/banks", tags=["banks"])


class BankOut(BaseModel):
    id: str
    name: str
    country: str
    formats: list[str]
    logo_url: str


# Banks whose statements the importer understands (see services/importers).
_BANKS = [
    {
        "id": "mbank",
        "name": "MBank",
        "country": "KG",
        "formats": ["xls", "xlsx", "pdf"],
        "logo": "banks/mbank.png",
    },
]


@router.get("", response_model=list[BankOut])
async def list_banks(request: Request) -> list[BankOut]:
    """Public list of supported banks. Logo URLs are absolute and use the host the
    client called, so they work from the Android emulator (10.0.2.2) too."""
    return [
        BankOut(
            id=b["id"],
            name=b["name"],
            country=b["country"],
            formats=b["formats"],
            logo_url=str(request.url_for("static", path=b["logo"])),
        )
        for b in _BANKS
    ]
