"""MBank (Kyrgyzstan) statement parser for .xlsx / .xls / .pdf exports."""

from dataclasses import replace
from io import BytesIO

from app.services.importers import mbank_config, mbank_rules
from app.services.importers.base import ParsedRow, StatementParseError
from app.services.importers.normalize import RowNormalizer
from app.services.importers.readers import Table, detect_format, read_pdf, read_xls, read_xlsx


class MBankParser:
    bank = mbank_config.BANK_CODE

    def __init__(self) -> None:
        self.normalizer = RowNormalizer(mbank_config)

    def parse(self, content: bytes, file_name: str) -> list[ParsedRow]:
        fmt = detect_format(content, file_name)
        try:
            if fmt in ("xlsx", "xls"):
                tables = read_xlsx(content) if fmt == "xlsx" else read_xls(content)
                rows = self.normalizer.parse_tables(tables, carry_over=False)
                holder = mbank_rules.find_holder(_tables_text(tables))
            elif fmt == "pdf":
                rows = self.normalizer.parse_tables(read_pdf(content), carry_over=True)
                holder = mbank_rules.find_holder(_pdf_first_page_text(content))
            else:
                raise StatementParseError("Unsupported file type; upload .xlsx, .xls or .pdf")
        except StatementParseError:
            raise
        except Exception as exc:  # corrupt/unreadable file
            raise StatementParseError("Could not read the statement file") from exc
        return [_enrich(row, holder) for row in rows]


def _enrich(row: ParsedRow, holder: str | None) -> ParsedRow:
    title = mbank_rules.clean_title(row.description)
    category = mbank_rules.categorize(title, row.description, row.type, holder)
    return replace(row, description=title[:500], category=category)


def _tables_text(tables: list[Table], max_rows: int = 30) -> str:
    lines = []
    for table in tables:
        for row in table[:max_rows]:
            lines.append(" ".join(str(c) for c in row if c is not None))
    return "\n".join(lines)


def _pdf_first_page_text(content: bytes) -> str:
    import pdfplumber

    with pdfplumber.open(BytesIO(content)) as pdf:
        return pdf.pages[0].extract_text() or "" if pdf.pages else ""
