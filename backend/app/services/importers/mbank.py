"""MBank (Kyrgyzstan) statement parser for .xlsx / .xls / .pdf exports."""

from app.services.importers import mbank_config
from app.services.importers.base import ParsedRow, StatementParseError
from app.services.importers.normalize import RowNormalizer
from app.services.importers.readers import detect_format, read_pdf, read_xls, read_xlsx


class MBankParser:
    bank = mbank_config.BANK_CODE

    def __init__(self) -> None:
        self.normalizer = RowNormalizer(mbank_config)

    def parse(self, content: bytes, file_name: str) -> list[ParsedRow]:
        fmt = detect_format(content, file_name)
        try:
            if fmt == "xlsx":
                return self.normalizer.parse_tables(read_xlsx(content), carry_over=False)
            if fmt == "xls":
                return self.normalizer.parse_tables(read_xls(content), carry_over=False)
            if fmt == "pdf":
                return self.normalizer.parse_tables(read_pdf(content), carry_over=True)
        except StatementParseError:
            raise
        except Exception as exc:  # corrupt/unreadable file
            raise StatementParseError("Could not read the statement file") from exc
        raise StatementParseError("Unsupported file type; upload .xlsx, .xls or .pdf")
