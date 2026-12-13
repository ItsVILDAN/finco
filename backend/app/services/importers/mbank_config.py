"""Column-mapping configuration for MBank statements.

We do not have a real MBank export yet, so the parser is header-driven: it scans the
first rows of every sheet/table for a row whose cells match the aliases below, and uses
that row to map columns to fields. Once a real file is available, adjust ONLY this file
(aliases, date formats, skip markers, default currency) - the parsing code stays the same.

Matching works on normalized header text (lowercase, ё->е, collapsed whitespace,
trailing ':' / '*' / '.' removed):
  * ``exact``    - the whole cell equals the alias (strongest match);
  * ``contains`` - the cell contains the keyword (weaker; used as a fallback).
Earlier aliases win over later ones.

Note: an id column whose values are just 1..N (a row counter such as "№ п/п") is
ignored automatically, because using it for dedup would wrongly match unrelated rows.
"""

from dataclasses import dataclass, field


@dataclass(frozen=True)
class FieldAliases:
    exact: tuple[str, ...]
    contains: tuple[str, ...] = field(default_factory=tuple)


BANK_CODE = "mbank"
DEFAULT_CURRENCY = "KGS"

# Field order matters: fields are assigned in this order and a column is used once.
COLUMN_ALIASES: dict[str, FieldAliases] = {
    "date": FieldAliases(
        exact=(
            "дата операции",
            "дата и время",
            "дата и время операции",
            "дата транзакции",
            "дата",
            "күнү",
            "операция күнү",
            "transaction date",
            "operation date",
            "date",
            "date and time",
            "posting date",
        ),
        contains=("дата операц", "дата/время", "дата", "date"),
    ),
    "time": FieldAliases(exact=("время", "время операции", "убакыт", "time")),
    "external_id": FieldAliases(
        exact=(
            "номер операции",
            "номер транзакции",
            "id транзакции",
            "id операции",
            "референс",
            "референс операции",
            "номер документа",
            "номер",
            "№",
            "№ п/п док",
            "id",
            "transaction id",
            "reference",
            "ref",
            "ref no",
            "reference number",
            "код операции",
        ),
        contains=("референс", "reference", "номер операц", "номер транзак"),
    ),
    "description": FieldAliases(
        exact=(
            "описание",
            "описание операции",
            "операция",
            "назначение платежа",
            "назначение",
            "детали операции",
            "детали",
            "сүрөттөмө",
            "төлөмдүн максаты",
            "description",
            "details",
            "payment details",
            "narrative",
            "purpose",
        ),
        contains=("назначение", "описание", "детали", "description", "details"),
    ),
    "debit": FieldAliases(
        exact=(
            "расход",
            "расходы",
            "списание",
            "дебет",
            "сумма списания",
            "сумма расхода",
            "чыгаша",
            "чыгым",
            "debit",
            "withdrawal",
            "withdrawals",
            "expense",
            "outflow",
            "money out",
            "paid out",
        ),
        contains=("расход", "списан", "дебет", "debit", "withdraw"),
    ),
    "credit": FieldAliases(
        exact=(
            "приход",
            "поступление",
            "поступления",
            "зачисление",
            "кредит",
            "сумма зачисления",
            "сумма прихода",
            "киреше",
            "кирешелер",
            "credit",
            "deposit",
            "deposits",
            "income",
            "inflow",
            "money in",
            "paid in",
        ),
        contains=("приход", "поступлен", "зачислен", "кредит", "credit", "deposit"),
    ),
    "amount": FieldAliases(
        exact=(
            "сумма",
            "сумма операции",
            "сумма в валюте счета",
            "сумма в валюте операции",
            "amount",
            "transaction amount",
            "sum",
        ),
        contains=("сумма", "amount"),
    ),
    "currency": FieldAliases(
        exact=("валюта", "валюта операции", "валюта счета", "currency", "ccy", "cur"),
        contains=("валюта", "currency"),
    ),
    "direction": FieldAliases(
        exact=("тип", "тип операции", "вид операции", "type", "operation type", "dr/cr"),
    ),
}

# A header row must map ``date`` plus one of these amount layouts.
REQUIRED_AMOUNT_FIELDS: tuple[tuple[str, ...], ...] = (("amount",), ("debit",), ("credit",))

# How many leading rows of a sheet/table to search for the header.
HEADER_SEARCH_ROWS = 60

DATE_FORMATS: tuple[str, ...] = (
    "%d.%m.%Y %H:%M:%S",
    "%d.%m.%Y %H:%M",
    "%d.%m.%Y",
    "%d.%m.%y %H:%M:%S",
    "%d.%m.%y %H:%M",
    "%d.%m.%y",
    "%d/%m/%Y %H:%M:%S",
    "%d/%m/%Y %H:%M",
    "%d/%m/%Y",
    "%Y-%m-%d %H:%M:%S",
    "%Y-%m-%d %H:%M",
    "%Y-%m-%dT%H:%M:%S",
    "%Y-%m-%dT%H:%M",
    "%Y-%m-%d",
)

# Rows whose description/date cell starts with one of these are summary rows, not
# transactions (balances, totals, turnover).
SKIP_ROW_PREFIXES: tuple[str, ...] = (
    "итого",
    "всего",
    "остаток",
    "входящий остаток",
    "исходящий остаток",
    "баланс на",
    "обороты",
    "оборот за",
    "калдык",
    "жыйынтык",
    "total",
    "opening balance",
    "closing balance",
    "balance",
    "turnover",
)

# Values of a ``direction`` column (or text in a signed-amount layout) meaning expense.
EXPENSE_MARKERS: tuple[str, ...] = (
    "расход",
    "списание",
    "дебет",
    "debit",
    "dr",
    "expense",
    "withdrawal",
    "out",
    "чыгаша",
)
INCOME_MARKERS: tuple[str, ...] = (
    "приход",
    "поступление",
    "зачисление",
    "кредит",
    "credit",
    "cr",
    "income",
    "deposit",
    "in",
    "киреше",
)

# Currency spellings found in cells/headers -> ISO 4217.
CURRENCY_ALIASES: dict[str, str] = {
    "kgs": "KGS",
    "сом": "KGS",
    "som": "KGS",
    "сомов": "KGS",
    "с": "KGS",
    "usd": "USD",
    "$": "USD",
    "долл": "USD",
    "eur": "EUR",
    "€": "EUR",
    "евро": "EUR",
    "rub": "RUB",
    "руб": "RUB",
    "₽": "RUB",
    "kzt": "KZT",
    "тенге": "KZT",
    "₸": "KZT",
    "cny": "CNY",
    "uzs": "UZS",
    "try": "TRY",
    "gbp": "GBP",
}
