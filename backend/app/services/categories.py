import uuid

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.models import Category

OWN_ACCOUNTS = "Own accounts"

DEFAULT_CATEGORIES: list[tuple[str, str]] = [
    ("Food", "expense"),
    ("Transport", "expense"),
    ("Shopping", "expense"),
    ("Bills", "expense"),
    ("Health", "expense"),
    ("Entertainment", "expense"),
    ("Transfers", "expense"),
    (OWN_ACCOUNTS, "expense"),  # moves between own accounts; excluded from analytics
    ("Other", "expense"),
    ("Salary", "income"),
    ("Gifts", "income"),
    ("Other income", "income"),
]


def seed_default_categories(db: AsyncSession, user_id: uuid.UUID) -> None:
    db.add_all(Category(user_id=user_id, name=n, kind=k) for n, k in DEFAULT_CATEGORIES)


class CategoryResolver:
    """Matches category names (case-insensitive) for one user, creating missing ones."""

    def __init__(self, db: AsyncSession, user_id: uuid.UUID) -> None:
        self.db = db
        self.user_id = user_id
        self._cache: dict[str, Category] | None = None

    async def _load(self) -> dict[str, Category]:
        if self._cache is None:
            rows = await self.db.scalars(select(Category).where(Category.user_id == self.user_id))
            self._cache = {c.name.casefold(): c for c in rows}
        return self._cache

    async def resolve(self, name: str | None, kind: str) -> Category | None:
        if not name:
            return None
        cache = await self._load()
        key = name.strip().casefold()
        if key not in cache:
            category = Category(user_id=self.user_id, name=name.strip(), kind=kind)
            self.db.add(category)
            await self.db.flush()
            cache[key] = category
        return cache[key]
