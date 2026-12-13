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
            for table in page.find_tables():
                tables.append(_table_text(page, table))
    return tables


def _table_text(page: Any, table: Any) -> Table:
    """Cell texts, with the outer columns widened to the page edges.

    pdfplumber sometimes misses a table's outer border (seen on the last page of
    real MBank PDFs), which clips the first character of edge cells, e.g.
    "13.12.2026" became "3.12.2026". Widening only the outer edges is safe:
    there is nothing else on those table rows outside the table.
    """
    rows: Table = []
    for row in table.rows:
        cells = row.cells
        last = len(cells) - 1
        texts: list[Any] = []
        for i, cell in enumerate(cells):
            if cell is None:
                texts.append(None)
                continue
            x0, top, x1, bottom = cell
            if i == 0:
                x0 = 0
            if i == last:
                x1 = page.width
            texts.append(page.within_bbox((x0, top, x1, bottom), strict=False).extract_text() or "")
        rows.append(texts)
    return rows
