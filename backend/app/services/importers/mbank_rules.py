"""MBank-specific clean-up: readable titles and automatic categories.

Raw MBank descriptions are long technical strings (terminal ids, phone numbers,
payment UUIDs) and differ between the .xls and .pdf exports (the PDF prefixes an
operation header such as "Оплата по QR:"). ``clean_title`` reduces both to the
same short merchant/person name, which keeps the UI readable, avoids storing
phone numbers and payment ids, and makes the dedup fingerprint identical across
formats (importing the PDF after the XLS of the same period adds nothing).

Categories must use the app's default category names (see
``app.services.categories.DEFAULT_CATEGORIES`` and the mobile seed list).
"""

import re

from app.services.categories import OWN_ACCOUNTS

_WS = re.compile(r"\s+")
# PDF prefixes an operation header ("Оплата по QR:", "Cash-in:", "O!:"). Headers
# never contain ".", "/", "\\" or digits, unlike real details such as
# "Оплата услуг. Получатель: ..." or "QR/\"Аптека\"/2026-12-11 15:15".
_HEADER = re.compile(r"^[^:./\\\d]{2,40}:\s+")
_QR_RECIPIENT = re.compile(
    r"Получатель:\s*(?:Оплата|Перевод) по QR(?: Тулпар)?\.\s*([^/]*)/([^/]*)/([^/]+)/", re.I
)
_QR_SHORT = re.compile(r"^QR/(.+?)/\d{4}-\d{2}-\d{2}", re.I | re.S)
_PHONE = re.compile(r"Перевод по номеру телефона(?: qr)?\.\s*\d+/\s*([^/]+?)\s*/", re.I)
_MPAY = re.compile(r"Платеж по MPay\.\s*\d+/\s*(?:OTP\s+)?(.+?)/\s*Purpose", re.I | re.S)
_PAREN = re.compile(r"\(([^()]+)\)\s*$")
_SERVICE = re.compile(r"Получатель:\s*([^.]+?)\.\s*\d", re.I)
_CARD_ID = re.compile(r"^[A-Z]{1,2}\d{5,}$")
_PERSON = re.compile(r"^([А-ЯЁA-Z][а-яёa-z]+)\s+([А-ЯЁA-Z])\.?$")


def _ws(text: str) -> str:
    return _WS.sub(" ", text).strip()


def _strip_header(description: str) -> str:
    return _HEADER.sub("", description.strip(), count=1)


def _card_merchant(body: str) -> str | None:
    """'J390119\\KGZ\\BISHKEK\\UL IBRAIMOVA 115 2\\VTS GIPERMARKET 19\\ J390119\\'."""
    if body.count("\\") < 3:
        return None
    parts = [_ws(p) for p in body.split("\\")]
    parts = [p for p in parts if p and not _CARD_ID.match(p)]
    if not parts:
        return None
    merchant = parts[-1]
    return re.sub(r"^VTS\s+", "", merchant, flags=re.I)


def clean_title(description: str) -> str:
    body = _strip_header(description)
    flat = _ws(body)
    low = flat.casefold()

    if "перевод между счетами" in low or "перевод между своими счетами" in low:
        return "Own account transfer"
    if low.startswith(("апу ", "cash in")) or "(кэшин)" in low:
        return "Cash top-up"
    if m := _PHONE.search(flat):
        return m.group(1)
    if m := _MPAY.search(flat):
        name = m.group(1).strip()
        paren = _PAREN.search(name)
        return _ws(paren.group(1) if paren else name.replace('"', ""))
    if m := _QR_SHORT.match(flat):
        return _ws(m.group(1).replace('\\"', '"').strip('"'))
    if m := _QR_RECIPIENT.search(flat):
        name = m.group(3).strip()
        name = re.sub(r"^.*?Bank\s*-\s*", "", name)  # "O!Bank - МАРЛЕН Б." -> person
        return _ws(name.replace("_", " "))
    if merchant := _card_merchant(body):
        return merchant
    if m := _SERVICE.search(flat):
        name = m.group(1).strip()
        return f"Commission: {name}" if low.startswith("комиссия") else name
    return flat[:120] or "Transaction"


# (category, keywords) - first match wins; keywords are matched case-insensitively
# against the title and the raw description.
_RULES: tuple[tuple[str, tuple[str, ...]], ...] = (
    ("Transport", ("tulpar", "тулпар", "yandex taxi", "яндекс такси", "taxi", "такси", "namba")),
    ("Health", ("apteka", "аптека", "pharm", "фарм", "clinic", "клиника", "medical")),
    (
        "Food",
        (
            "gipermarket",
            "гипермаркет",
            "supermarket",
            "супермаркет",
            "market evropa",
            "globus",
            "глобус",
            "народный",
            "narodny",
            "frunze",
            "фрунзе",
            "kantin",
            "кантин",
            "plov",
            "плов",
            "cafe",
            "кафе",
            "coffee",
            "кофе",
            "restoran",
            "ресторан",
            "burger",
            "pizza",
            "пицца",
            "doner",
            "шаурма",
            "ашкана",
        ),
    ),
    ("Entertainment", ("kosmopark", "космопарк", "cinema", "кинотеатр", "bowling", "steam")),
    ("Bills", ("комиссия", "o!", "megacom", "мегаком", "beeline", "билайн", "электр", "elcat")),
    (
        "Shopping",
        ("sooda", "wildberries", "ozon", "lalafo", "dordoi", "дордой", "zara", "lc waikiki"),
    ),
)


def is_holder(name: str, holder: str | None) -> bool:
    """'Вилдан Д.' matches holder 'ДУШОБАЕВ ВИЛДАН ГАЙРАТБЕКОВИЧ'."""
    if not holder:
        return False
    m = _PERSON.match(name.strip())
    if not m:
        return False
    first, initial = m.group(1).casefold(), m.group(2).casefold()
    tokens = [t.casefold() for t in holder.split()]
    if first not in tokens:
        return False
    return any(t != first and t.startswith(initial) for t in tokens)


def categorize(title: str, description: str, tx_type: str, holder: str | None) -> str | None:
    low = f"{title}\n{description}".casefold()
    if title == "Own account transfer":
        return OWN_ACCOUNTS
    is_person_transfer = "перевод по номеру телефона" in low or "перевод по qr" in low
    if is_person_transfer and is_holder(title, holder):
        return OWN_ACCOUNTS  # money moved from the holder's own account in another bank
    if title == "Cash top-up":
        return "Other income" if tx_type == "income" else None
    # For transfers to people only the name counts (the raw text has bank names
    # like "O!Bank" that would otherwise look like the O! mobile operator).
    haystack = title.casefold() if is_person_transfer else low
    for category, keywords in _RULES:
        if any(k in haystack for k in keywords):
            return category
    if is_person_transfer:
        return "Transfers"
    return "Other income" if tx_type == "income" else "Other"


_HOLDER_LINE = re.compile(r"(?:ФИО/Наименование клиента|Клиент)\s*:\s*(.+)", re.I)
_PATRONYMIC = re.compile(
    r"\b([А-ЯЁ]{2,})\s+([А-ЯЁ]{2,})\s+([А-ЯЁ]{2,}(?:ОВИЧ|ЕВИЧ|ИЧ|ОВНА|ЕВНА|ИЧНА|ИНИЧНА|КЫЗЫ|УУЛУ))\b"
)


def find_holder(text: str) -> str | None:
    """Account holder's full name from statement header text."""
    if m := _HOLDER_LINE.search(text):
        name = _ws(m.group(1))
        if name:
            return name
    if m := _PATRONYMIC.search(_ws(text)):
        return " ".join(m.groups())
    # PDF layout interleaves the name with the balances ("ДУШОБАЕВ ВИЛДАН\n789,26 KGS
    # ...\nГАЙРАТБЕКОВИЧ"): take the all-caps Cyrillic words of the page header.
    header = text.split("Дата операции", 1)[0]
    words = re.findall(r"\b[А-ЯЁ]{3,}\b", header)
    if 2 <= len(words) <= 4:
        return " ".join(words)
    return None
