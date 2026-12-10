from datetime import datetime

from app.services.importers import MBankParser, mbank_config
from app.services.importers.normalize import RowNormalizer
from tests.conftest import FIXTURES
from tests.fixtures.make_fixtures import ledger_between


def test_parse_debit_credit_fixture() -> None:
    content = (FIXTURES / "mbank_nov_jan.xlsx").read_bytes()
    rows = MBankParser().parse(content, "mbank_nov_jan.xlsx")
    expected = ledger_between(datetime(2026, 11, 1), datetime(2027, 2, 1))
    assert len(rows) == len(expected)  # header, client info, balances and totals skipped
    for row, (when, desc, amount) in zip(rows, expected, strict=True):
        assert row.date == when
        assert row.description == desc
        assert row.amount_minor == round(abs(amount) * 100)
        assert row.type == ("income" if amount > 0 else "expense")
        assert row.currency == "KGS"
        assert row.external_id is None  # "№" row counter is not a bank id


def test_parse_signed_sample_fixture() -> None:
    content = (FIXTURES / "mbank_sample.xlsx").read_bytes()
    rows = MBankParser().parse(content, "statement.xlsx")
    assert len(rows) == 5  # balance and total rows skipped
    assert rows[0].external_id == "MB-0001-7781" and rows[0].type == "expense"
    assert rows[2].type == "income" and rows[2].amount_minor == 1_500_000
    steam = rows[3]
    assert (steam.currency, steam.amount_minor, steam.date) == (
        "USD",
        1299,
        datetime(2026, 11, 9, 21, 15),
    )


def test_normalizer_pdf_like_tables_english_headers() -> None:
    """Tables as pdfplumber returns them: wrapped cells, header repeated on page 2,
    continuation table without a header, separate Debit/Credit columns."""
    norm = RowNormalizer(mbank_config)
    page1 = [
        ["Account statement", None, None, None, None],
        ["Date", "Transaction ID", "Description", "Debit", "Credit"],
        ["03.11.2026\n14:22", "889001", "Globus\nSupermarket", "1,234.56", ""],
        ["2026-11-04", "889002", "Salary", "", "50 000,00"],
        ["Opening balance", None, None, None, "10 000,00"],
    ]
    page2 = [
        ["05.11.2026 08:00:15", "889003", "Taxi", "(320.00)", None],
        ["Total", None, None, "1 554,56", "50 000,00"],
    ]
    rows = norm.parse_tables([page1, page2], carry_over=True)
    assert [(r.date, r.description, r.amount_minor, r.type, r.external_id) for r in rows] == [
        (datetime(2026, 11, 3, 14, 22), "Globus Supermarket", 123456, "expense", "889001"),
        (datetime(2026, 11, 4), "Salary", 5_000_000, "income", "889002"),
        (datetime(2026, 11, 5, 8, 0, 15), "Taxi", 32000, "expense", "889003"),
    ]


def test_amount_parsing_variants() -> None:
    norm = RowNormalizer(mbank_config)
    cases = {
        "1 234,56": "1234.56",
        "1,234.56": "1234.56",
        "1.234,56": "1234.56",
        "-250": "-250",
        "−99,9": "-99.9",
        "12 000 KGS": "12000",
        "1,234,567": "1234567",
    }
    for text, expected in cases.items():
        amount, _ = norm.parse_amount(text)
        assert str(amount) == expected, text
    assert norm.parse_amount("12 000 KGS")[1] == "KGS"
