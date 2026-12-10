"""Fingerprints for imported statement rows (used when the bank gives no transaction id)."""

import hashlib
import re
from collections import Counter

from app.services.importers.base import ParsedRow

_WS = re.compile(r"\s+")


def normalize_description(text: str) -> str:
    return _WS.sub(" ", text.replace("ё", "е").replace("Ё", "Е")).strip().casefold()


def _identity(bank: str, row: ParsedRow) -> str:
    signed = row.amount_minor if row.type == "income" else -row.amount_minor
    return "|".join(
        (
            bank,
            row.date.strftime("%Y-%m-%dT%H:%M"),
            str(signed),
            row.currency.upper(),
            normalize_description(row.description),
        )
    )


def fingerprints(bank: str, rows: list[ParsedRow]) -> list[str]:
    """sha256 of (bank, minute, signed amount_minor, currency, normalized description,
    occurrence index of that identical tuple within the file).

    The occurrence index keeps two genuinely identical operations (e.g. two equal coffees
    in the same minute) distinct, while re-importing the same period reproduces the same
    fingerprints, so overlapping statements are idempotent.
    """
    seen: Counter[str] = Counter()
    result: list[str] = []
    for row in rows:
        identity = _identity(bank, row)
        occurrence = seen[identity]
        seen[identity] += 1
        result.append(hashlib.sha256(f"{identity}|{occurrence}".encode()).hexdigest())
    return result
