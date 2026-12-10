"""Turn statement files into plain tables: list of blocks, each a list of rows of cells."""

from io import BytesIO
from typing import Any

Table = list[list[Any]]


def detect_format(content: bytes, file_name: str) -> str | None:
    if content.startswith(b"%PDF"):
        return "pdf"
    if content.startswith(b"PK\x03\x04"):
        return "xlsx"
    if content.startswith(b"\xd0\xcf\x11\xe0\xa1\xb1\x1a\xe1"):
        return "xls"
    lower = file_name.lower()
    for ext in ("xlsx", "xls", "pdf"):
        if lower.endswith("." + ext):
            return ext
    return None


def read_xlsx(content: bytes) -> list[Table]:
    import openpyxl

    workbook = openpyxl.load_workbook(BytesIO(content), read_only=True, data_only=True)
    try:
        return [
            [list(row) for row in sheet.iter_rows(values_only=True)]
            for sheet in workbook.worksheets
        ]
    finally:
        workbook.close()


def read_xls(content: bytes) -> list[Table]:
    import xlrd

    book = xlrd.open_workbook(file_contents=content)
    tables: list[Table] = []
    for sheet in book.sheets():
        table: Table = []
        for r in range(sheet.nrows):
            row: list[Any] = []
            for cell in sheet.row(r):
                if cell.ctype == xlrd.XL_CELL_DATE:
                    row.append(xlrd.xldate_as_datetime(cell.value, book.datemode))
                elif cell.ctype in (xlrd.XL_CELL_EMPTY, xlrd.XL_CELL_BLANK):
                    row.append(None)
                else:
                    row.append(cell.value)
            table.append(row)
        tables.append(table)
    return tables


def read_pdf(content: bytes) -> list[Table]:
    """Each table found by pdfplumber on each page becomes one block (in page order)."""
    import pdfplumber

    tables: list[Table] = []
    with pdfplumber.open(BytesIO(content)) as pdf:
        for page in pdf.pages:
            for table in page.extract_tables():
                tables.append([list(row) for row in table])
    return tables
