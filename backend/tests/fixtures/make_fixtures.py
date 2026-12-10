"""Generate synthetic, MBank-like statement files used by the tests.

All data is fake. Run from backend/:  uv run python -m tests.fixtures.make_fixtures

Produces:
  * mbank_nov_jan.xlsx / mbank_dec_feb.xlsx - two overlapping statement periods
    (Nov 2026-Jan 2027 and Dec 2026-Feb 2027) with separate "Приход"/"Расход" columns,
    text dates "dd.MM.yyyy HH:mm" and text amounts like "1 250,00". No bank ids, so
    deduplication relies on fingerprints.
  * mbank_sample.xlsx - one period with a signed "Сумма" column, a "Референс" id column,
    native Excel datetimes, a currency column and balance/total rows to ignore.
"""

from datetime import datetime
from pathlib import Path

from openpyxl import Workbook

HERE = Path(__file__).parent

# (date, description, signed amount in KGS)
LEDGER: list[tuple[datetime, str, float]] = [
    (datetime(2026, 11, 1, 10, 0), "Зачисление заработной платы", 85000.00),
    (datetime(2026, 11, 3, 14, 22), "Globus Supermarket Bishkek", -2350.50),
    (datetime(2026, 11, 7, 8, 45), "Yandex Go", -320.00),
    (datetime(2026, 11, 12, 19, 5), "Кафе Navat", -1480.00),
    (datetime(2026, 11, 20, 12, 0), "Оплата коммунальных услуг", -4200.00),
    (datetime(2026, 12, 1, 10, 0), "Зачисление заработной платы", 85000.00),
    (datetime(2026, 12, 5, 9, 15), "Coffee Bean", -250.00),
    (datetime(2026, 12, 5, 9, 15), "Coffee Bean", -250.00),  # genuinely identical twin
    (datetime(2026, 12, 10, 17, 30), "Globus Supermarket Bishkek", -3120.75),
    (datetime(2026, 12, 24, 13, 40), "Перевод с карты на карту", -10000.00),
    (datetime(2026, 12, 28, 20, 10), "Подарок от друга", 5000.00),
    (datetime(2027, 1, 2, 10, 0), "Зачисление заработной платы", 85000.00),
    (datetime(2027, 1, 9, 11, 11), "Аптека Неман", -890.00),
    (datetime(2027, 1, 15, 18, 0), "Кинотеатр Cosmopark", -700.00),
    (datetime(2027, 1, 22, 9, 30), "Yandex Go", -410.00),
    (datetime(2027, 2, 1, 10, 0), "Зачисление заработной платы", 87000.00),
    (datetime(2027, 2, 4, 15, 20), "Globus Supermarket Bishkek", -2780.30),
    (datetime(2027, 2, 14, 19, 45), "Ресторан Supara", -6500.00),
    (datetime(2027, 2, 20, 12, 0), "Оплата коммунальных услуг", -4350.00),
]


def ledger_between(start: datetime, end: datetime) -> list[tuple[datetime, str, float]]:
    return [row for row in LEDGER if start <= row[0] < end]


def _money(value: float) -> str:
    whole, frac = f"{abs(value):.2f}".split(".")
    groups = []
    while whole:
        groups.insert(0, whole[-3:])
        whole = whole[:-3]
    return " ".join(groups) + "," + frac


def write_debit_credit_statement(
    path: Path, start: datetime, end: datetime, period_label: str
) -> None:
    wb = Workbook()
    ws = wb.active
    ws.title = "Выписка"
    ws.append(["MBANK"])
    ws.append(["Выписка по счету"])
    ws.append(["Клиент:", "Тестов Тест Тестович"])
    ws.append(["Счет:", "1030000000000000"])
    ws.append(["Валюта счета:", "KGS"])
    ws.append(["Период:", period_label])
    ws.append(["Входящий остаток:", "10 000,00"])
    ws.append([])
    ws.append(["№", "Дата операции", "Описание операции", "Приход", "Расход", "Остаток"])
    balance = 10000.0
    income_total = expense_total = 0.0
    for i, (when, desc, amount) in enumerate(ledger_between(start, end), start=1):
        balance += amount
        if amount > 0:
            income_total += amount
        else:
            expense_total -= amount
        ws.append(
            [
                i,
                when.strftime("%d.%m.%Y %H:%M"),
                desc,
                _money(amount) if amount > 0 else "",
                _money(amount) if amount < 0 else "",
                _money(balance),
            ]
        )
    ws.append([None, "Итого обороты", None, _money(income_total), _money(expense_total), None])
    ws.append([None, "Исходящий остаток", None, None, None, _money(balance)])
    wb.save(path)


def write_signed_sample(path: Path) -> None:
    wb = Workbook()
    ws = wb.active
    ws.title = "Statement"
    ws.append(["MBANK - выписка по карте"])
    ws.append(["Период: 01.11.2026 - 30.11.2026"])
    ws.append(["Остаток на начало периода", 5000])
    ws.append([])
    ws.append(["Дата", "Референс", "Назначение платежа", "Сумма", "Валюта"])
    rows = [
        (datetime(2026, 11, 2, 9, 30), "MB-0001-7781", "Пополнение баланса O!", -200.0, "KGS"),
        (datetime(2026, 11, 3, 14, 22), "MB-0002-1180", "Globus Supermarket", -2350.5, "KGS"),
        (datetime(2026, 11, 5, 12, 0), "MB-0003-5532", "Входящий перевод", 15000.0, "KGS"),
        (datetime(2026, 11, 9, 21, 15), "MB-0004-9020", "Steam purchase", -12.99, "USD"),
        (datetime(2026, 11, 18, 16, 40), "MB-0005-3307", "Аптека Неман", -890.0, "KGS"),
    ]
    for when, ref, desc, amount, ccy in rows:
        ws.append([when, ref, desc, amount, ccy])
        ws.cell(row=ws.max_row, column=1).number_format = "dd.mm.yyyy hh:mm"
    ws.append([])
    ws.append(["Итого", None, None, 11547.51, None])
    ws.append(["Остаток на конец периода", None, None, 16547.51, None])
    wb.save(path)


def main() -> None:
    write_debit_credit_statement(
        HERE / "mbank_nov_jan.xlsx",
        datetime(2026, 11, 1),
        datetime(2027, 2, 1),
        "01.11.2026 - 31.01.2027",
    )
    write_debit_credit_statement(
        HERE / "mbank_dec_feb.xlsx",
        datetime(2026, 12, 1),
        datetime(2027, 3, 1),
        "01.12.2026 - 28.02.2027",
    )
    write_signed_sample(HERE / "mbank_sample.xlsx")
    print("Fixtures written to", HERE)


if __name__ == "__main__":
    main()
