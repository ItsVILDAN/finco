from app.services.importers.base import ParsedRow, StatementParseError, StatementParser
from app.services.importers.mbank import MBankParser


def get_parser(content: bytes, file_name: str) -> StatementParser:
    """Pick a parser for the uploaded file. Only MBank is supported for now."""
    return MBankParser()


__all__ = ["MBankParser", "ParsedRow", "StatementParseError", "StatementParser", "get_parser"]
