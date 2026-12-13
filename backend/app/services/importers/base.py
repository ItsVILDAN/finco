"""Common types for bank statement parsers."""

from dataclasses import dataclass
from datetime import datetime
from typing import Literal, Protocol


@dataclass(frozen=True)
class ParsedRow:
    date: datetime  # naive local time
    description: str
    amount_minor: int  # always positive
    currency: str  # ISO 4217
    type: Literal["income", "expense"]
    external_id: str | None = None
    category: str | None = None  # suggested category name (bank-specific rules)


class StatementParseError(ValueError):
    """The file could not be read as a supported statement."""


class StatementParser(Protocol):
    bank: str

    def parse(self, content: bytes, file_name: str) -> list[ParsedRow]: ...
