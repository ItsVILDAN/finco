"""MBank title clean-up and auto-categorization (synthetic examples, no real data)."""

import pytest

from app.services.categories import OWN_ACCOUNTS
from app.services.importers.mbank_rules import categorize, clean_title, find_holder, is_holder

HOLDER = "ИВАНОВ АЙБЕК ТАЛАНТОВИЧ"


@pytest.mark.parametrize(
    ("raw", "title"),
    [
        ("Перевод между своими счетами: Перевод между счетами", "Own account transfer"),
        ("Перевод между счетами", "Own account transfer"),
        ("Cash-in: АПУ 10001. Номер транзакции: UMAI_1.", "Cash top-up"),
        ("CASH IN PT_000001 ФИЛИАЛ Г. БИШКЕК. Номер транзакции: x.", "Cash top-up"),
        (
            "Перевод по номеру телефона qr. 996700000001/ Азамат К./ / Сумма 100.00 KGS",
            "Азамат К.",
        ),
        (
            'Платеж по MPay: Платеж по MPay. 996000000001/ OTP ОСОО "ТЕСТ" (YANDEX TAXI)/ '
            "Purpose of payment id: abc/ Сумма 150.00 KGS",
            "YANDEX TAXI",
        ),
        ("Оплата по QR: QR/KANTIN/2026-01-02 12:00:00/MKSA_S_x/QR_452 01a.", "KANTIN"),
        ('QR/"Аптека 12"/2026-01-02 12:00:00/MKSA-x/QR_452 01a.', "Аптека 12"),
        (
            "Оплата по QR Тулпар: Оплата услуг. Получатель: Оплата по QR Тулпар. "
            "1/1/TULPAR/17.00 01a/9f Сумма 17.00 KGS",
            "TULPAR",
        ),
        (
            "Оплата услуг. Получатель: Перевод по QR. 996700000002/996700000002/"
            "O!Bank - БЕКЖАН Т./500.00 01a/9f Сумма 500.00 KGS",
            "БЕКЖАН Т.",
        ),
        (
            "Операции по карте: J000001\\KGZ\\BISHKEK\\UL TEST 1\\VTS GIPERMARKET 7\\ J000001\\",
            "GIPERMARKET 7",
        ),
        ("TT000001\\417\\Bishkek\\TULPAR-CARD\\ TT000001\\", "TULPAR-CARD"),
        ("O!: Оплата услуг. Получатель: O!. 996700000003/50.00 01a/1 Сумма 50.00 KGS", "O!"),
        (
            "O!: Комиссия за платеж в MBank Online Оплата услуг. Получатель: O!. "
            "996700000003/50.00 01a/1 Сумма 50.00 KGS",
            "Commission: O!",
        ),
    ],
)
def test_clean_title(raw: str, title: str) -> None:
    assert clean_title(raw) == title


def test_pdf_header_and_xls_body_give_same_title() -> None:
    body = "QR/KANTIN/2026-01-02 12:00:00/MKSA_S_x/QR_452 01a."
    assert clean_title(f"Оплата по QR: {body}") == clean_title(body)


def test_holder_detection_and_matching() -> None:
    assert find_holder(f"ФИО/Наименование клиента: {HOLDER}") == HOLDER
    pdf_header = "Клиент Баланс\nИВАНОВ АЙБЕК\n100,00 KGS 200,00 KGS\nТАЛАНТОВИЧ\nДата операции"
    assert find_holder(pdf_header) == HOLDER
    assert is_holder("Айбек И.", HOLDER)
    assert not is_holder("Айбек К.", HOLDER)
    assert not is_holder("Азамат И.", HOLDER)
    assert not is_holder("Айбек И.", None)


@pytest.mark.parametrize(
    ("title", "raw", "tx_type", "category"),
    [
        ("Own account transfer", "Перевод между счетами", "income", OWN_ACCOUNTS),
        ("Айбек И.", "Перевод по номеру телефона. 1/ Айбек И./", "income", OWN_ACCOUNTS),
        ("Азамат К.", "Перевод по номеру телефона qr. 1/ Азамат К./", "expense", "Transfers"),
        ("БЕКЖАН Т.", "Получатель: Перевод по QR. 1/1/O!Bank - БЕКЖАН Т./", "expense", "Transfers"),
        ("TULPAR", "Оплата по QR Тулпар", "expense", "Transport"),
        ("YANDEX TAXI", "Платеж по MPay", "expense", "Transport"),
        ("GIPERMARKET 7", "card", "expense", "Food"),
        ("Аптека 12", "QR", "expense", "Health"),
        ("O!", "Получатель: O!.", "expense", "Bills"),
        ("Cash top-up", "АПУ 1", "income", "Other income"),
        ("Unknown shop", "QR", "expense", "Other"),
    ],
)
def test_categorize(title: str, raw: str, tx_type: str, category: str) -> None:
    assert categorize(title, raw, tx_type, HOLDER) == category
