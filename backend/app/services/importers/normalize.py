"""Header detection and row normalization shared by the XLS/XLSX and PDF readers.

Everything bank-specific (column names, date formats, skip markers) lives in a config
module (see ``mbank_config``); this module only implements the generic algorithm.
"""

import re
from dataclasses import dataclass, field
from datetime import date, datetime, time, timedelta
from decimal import Decimal, InvalidOperation
from types import ModuleType
from typing import Any

from app.services.importers.base import ParsedRow
from app.services.importers.readers import Table

_WS = re.compile(r"\s+")
_PAREN = re.compile(r"\(([^)]*)\)")
_ISO_CCY = re.compile(r"\b([A-Z]{3})\b")
_EXCEL_EPOCH = datetime(1899, 12, 30)


def norm_text(value: Any) -> str:
    if value is None:
        return ""
    text = str(value).replace(" ", " ").replace("ё", "е").replace("Ё", "Е")
    return _WS.sub(" ", text).strip()


def norm_header(value: Any) -> str:
    return norm_text(value).lower().strip(" :*.")


@dataclass
class ColumnMap:
    columns: dict[str, int]
    # Currency found in a header such as "Сумма (KGS)", per column index.
    header_currency: dict[int, str] = field(default_factory=dict)

    def get(self, row: list[Any], name: str) -> Any:
        idx = self.columns.get(name)
        if idx is None or idx >= len(row):
            return None
        return row[idx]


class RowNormalizer:
    """Generic, config-driven statement table normalizer."""

    def __init__(self, config: ModuleType) -> None:
        self.cfg = config

    # ---------- header detection ----------
    def _match_score(self, cell: str, field_name: str) -> int:
        aliases = self.cfg.COLUMN_ALIASES[field_name]
        bare = _PAREN.sub("", cell).strip(" :*.")
        for i, alias in enumerate(aliases.exact):
            if bare == alias or cell == alias:
                return 1000 - i
        if len(cell) <= 40:
            for i, keyword in enumerate(aliases.contains):
                if keyword in cell:
                    return 500 - i
        return 0

    def match_header_row(self, row: list[Any]) -> ColumnMap | None:
        cells = [norm_header(c) for c in row]
        assigned: dict[str, int] = {}
        used: set[int] = set()
        for field_name in self.cfg.COLUMN_ALIASES:
            best: tuple[int, int] | None = None
            for col, cell in enumerate(cells):
                if col in used or not cell:
                    continue
                score = self._match_score(cell, field_name)
                if score and (best is None or score > best[0]):
                    best = (score, col)
            if best is not None:
                assigned[field_name] = best[1]
                used.add(best[1])
        if "date" not in assigned:
            return None
        if not any(all(f in assigned for f in req) for req in self.cfg.REQUIRED_AMOUNT_FIELDS):
            return None
        header_currency: dict[int, str] = {}
        for name in ("amount", "debit", "credit"):
            if name in assigned:
                for inner in _PAREN.findall(cells[assigned[name]]):
                    ccy = self.currency_from_text(inner)
                    if ccy:
                        header_currency[assigned[name]] = ccy
        return ColumnMap(assigned, header_currency)

    def detect_header(self, table: Table) -> tuple[int, ColumnMap] | None:
        best: tuple[int, ColumnMap] | None = None
        for idx, row in enumerate(table[: self.cfg.HEADER_SEARCH_ROWS]):
            mapping = self.match_header_row(row)
            if mapping and (best is None or len(mapping.columns) > len(best[1].columns)):
                best = (idx, mapping)
        return best

    # ---------- value parsing ----------
    def currency_from_text(self, text: str) -> str | None:
        if not text:
            return None
        match = _ISO_CCY.search(text.upper())
        if match and match.group(1).lower() in self.cfg.CURRENCY_ALIASES:
            return self.cfg.CURRENCY_ALIASES[match.group(1).lower()]
        for token in re.findall(r"[^\d\s.,+\-()]+", text.lower()):
            if token in self.cfg.CURRENCY_ALIASES:
                return self.cfg.CURRENCY_ALIASES[token]
        return None

    def parse_amount(self, value: Any) -> tuple[Decimal | None, str | None]:
        """Returns (signed amount, currency found in the cell)."""
        if value is None or isinstance(value, bool):
            return None, None
        if isinstance(value, int | float | Decimal):
            return Decimal(str(value)), None
        text = norm_text(value)
        if not text or text in {"-", "—", "–"}:
            return None, None
        currency = self.currency_from_text(text)
        negative = text.startswith(("-", "−", "–")) or (text.startswith("(") and ")" in text)
        digits = re.sub(r"[^\d.,]", "", text)
        if not digits or not any(ch.isdigit() for ch in digits):
            return None, currency
        if "," in digits and "." in digits:
            if digits.rfind(",") > digits.rfind("."):
                digits = digits.replace(".", "").replace(",", ".")
            else:
                digits = digits.replace(",", "")
        elif "," in digits:
            head, _, tail = digits.rpartition(",")
            if digits.count(",") == 1 and 1 <= len(tail) <= 2:
                digits = head + "." + tail
            else:
                digits = digits.replace(",", "")
        elif digits.count(".") > 1:
            digits = digits.replace(".", "")
        try:
            amount = Decimal(digits)
        except InvalidOperation:
            return None, currency
        return (-amount if negative else amount), currency

    @staticmethod
    def to_minor(amount: Decimal) -> int:
        return int((abs(amount) * 100).quantize(Decimal("1")))

    def parse_date(self, value: Any) -> datetime | None:
        if value is None:
            return None
        if isinstance(value, datetime):
            return value.replace(tzinfo=None)
        if isinstance(value, date):
            return datetime.combine(value, time())
        if isinstance(value, int | float) and 20000 < value < 80000:  # Excel serial date
            return _EXCEL_EPOCH + timedelta(days=float(value))
        text = norm_text(value)
        if not text:
            return None
        for fmt in self.cfg.DATE_FORMATS:
            try:
                return datetime.strptime(text, fmt)
            except ValueError:
                continue
        try:
            return datetime.fromisoformat(text).replace(tzinfo=None)
        except ValueError:
            return None

    @staticmethod
    def parse_time(value: Any) -> time | None:
        if value is None:
            return None
        if isinstance(value, time):
            return value
        if isinstance(value, datetime):
            return value.time()
        if isinstance(value, float) and 0 <= value < 1:  # Excel fraction of a day
            seconds = round(value * 86400)
            return time(seconds // 3600, seconds % 3600 // 60, seconds % 60)
        text = norm_text(value)
        for fmt in ("%H:%M:%S", "%H:%M"):
            try:
                return datetime.strptime(text, fmt).time()
            except ValueError:
                continue
        return None

    def _direction(self, value: Any) -> str | None:
        text = norm_header(value)
        if not text:
            return None
        words = set(re.findall(r"\w+", text))
        if any(m in words or (len(m) > 3 and m in text) for m in self.cfg.EXPENSE_MARKERS):
            return "expense"
        if any(m in words or (len(m) > 3 and m in text) for m in self.cfg.INCOME_MARKERS):
            return "income"
        return None

    def _is_summary_row(self, *texts: str) -> bool:
        for text in texts:
            lowered = text.lower()
            if lowered.startswith(self.cfg.SKIP_ROW_PREFIXES):
                return True
        return False

    @staticmethod
    def _external_id(value: Any) -> str | None:
        if value is None:
            return None
        if isinstance(value, float) and value.is_integer():
            value = int(value)
        text = norm_text(value)
        return text[:128] or None

    # ---------- rows ----------
    def normalize_row(
        self, row: list[Any], mapping: ColumnMap, statement_currency: str | None
    ) -> ParsedRow | None:
        if not any(norm_text(c) for c in row):
            return None
        description = norm_text(mapping.get(row, "description"))
        date_cell = mapping.get(row, "date")
        if self._is_summary_row(description, norm_text(date_cell)):
            return None
        when = self.parse_date(date_cell)
        if when is None:
            return None
        if "time" in mapping.columns and when.time() == time():
            tm = self.parse_time(mapping.get(row, "time"))
            if tm is not None:
                when = datetime.combine(when.date(), tm)

        amount: Decimal | None = None
        tx_type: str | None = None
        cell_ccy: str | None = None
        amount_col: int | None = None
        debit, debit_ccy = self.parse_amount(mapping.get(row, "debit"))
        credit, credit_ccy = self.parse_amount(mapping.get(row, "credit"))
        if debit:
            amount, tx_type, cell_ccy = debit, "expense", debit_ccy
            amount_col = mapping.columns["debit"]
        elif credit:
            amount, tx_type, cell_ccy = credit, "income", credit_ccy
            amount_col = mapping.columns["credit"]
        else:
            signed, cell_ccy = self.parse_amount(mapping.get(row, "amount"))
            if signed:
                amount = signed
                amount_col = mapping.columns["amount"]
                tx_type = self._direction(mapping.get(row, "direction")) or (
                    "expense" if signed < 0 else "income"
                )
        if not amount or tx_type is None:
            return None
        amount_minor = self.to_minor(amount)
        if amount_minor == 0:
            return None

        currency = (
            self.currency_from_text(norm_text(mapping.get(row, "currency")))
            or cell_ccy
            or (mapping.header_currency.get(amount_col) if amount_col is not None else None)
            or statement_currency
            or self.cfg.DEFAULT_CURRENCY
        )
        return ParsedRow(
            date=when,
            description=description[:500],
            amount_minor=amount_minor,
            currency=currency,
            type=tx_type,  # type: ignore[arg-type]
            external_id=self._external_id(mapping.get(row, "external_id")),
        )

    def _statement_currency(self, rows: Table) -> str | None:
        for row in rows:
            text = " ".join(norm_text(c) for c in row if c is not None)
            if "валют" in text.lower() or "currency" in text.lower():
                ccy = self.currency_from_text(text)
                if ccy:
                    return ccy
        return None

    def parse_tables(self, tables: list[Table], carry_over: bool) -> list[ParsedRow]:
        """Normalize all transaction rows of all tables.

        ``carry_over``: a table without its own header reuses the previous table's column
        mapping (PDF statements often repeat or drop the header on following pages).
        """
        result: list[ParsedRow] = []
        mapping: ColumnMap | None = None
        currency: str | None = None
        for table in tables:
            detected = self.detect_header(table)
            if detected is not None:
                header_idx, mapping = detected
                currency = self._statement_currency(table[:header_idx]) or currency
                data = table[header_idx + 1 :]
            elif carry_over and mapping is not None:
                data = table
            else:
                continue
            block: list[ParsedRow] = []
            for row in data:
                if self.match_header_row(row) is not None:  # repeated header
                    continue
                parsed = self.normalize_row(row, mapping, currency)
                if parsed is not None:
                    block.append(parsed)
            result.extend(_drop_row_counter_ids(block))
            if not carry_over:
                mapping = None
        return result


def _drop_row_counter_ids(rows: list[ParsedRow]) -> list[ParsedRow]:
    """If the "id" column is just a 1..N row counter, it is not a bank id: drop it."""
    ids = [r.external_id for r in rows]
    if len(rows) < 2 or not all(i is not None and i.isdigit() for i in ids):
        return rows
    numbers = [int(i) for i in ids if i is not None]
    start = numbers[0]
    ascending = numbers == list(range(start, start + len(numbers)))
    descending = numbers == list(range(start, start - len(numbers), -1))
    if (ascending or descending) and min(numbers) <= 10_000:
        return [
            ParsedRow(r.date, r.description, r.amount_minor, r.currency, r.type, None) for r in rows
        ]
    return rows
