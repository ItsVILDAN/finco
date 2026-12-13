"""AI assistant: aggregate a user's transactions and ask Gemini for an analysis.

Only aggregated numbers (monthly totals, category totals, changes, the 5 largest expense
amounts without descriptions) leave the server - never descriptions, ids or account data.
"""

import hashlib
import json
import uuid
from collections import defaultdict
from datetime import date, datetime, time, timedelta
from typing import Any

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.security import utcnow
from app.models import AiCache, Category, Transaction
from app.services.ai_client import AIClient
from app.services.categories import OWN_ACCOUNTS

SYSTEM_INSTRUCTION = (
    "You are Finco's friendly personal-finance assistant. You receive ONLY aggregated "
    "statistics about one user's income and expenses (amounts are in major currency units). "
    "Write a concise analysis in Markdown (at most ~250 words) using short headings and "
    "bullet points: 1) the overall picture for the period, 2) the biggest spending "
    "categories, 3) notable month-over-month changes or unusual increases, 4) 2-4 practical, "
    "specific savings tips grounded in the numbers. If the user asked a question, answer it "
    "first and directly using the data. Do not invent numbers that are not in the data. "
    "End with the line: '_This is not financial advice._'"
)


def _major(minor: int) -> float:
    return round(minor / 100, 2)


def _pct_change(old: int, new: int) -> float | None:
    if old == 0:
        return None
    return round((new - old) / old * 100, 1)


async def build_aggregates(
    db: AsyncSession, user_id: uuid.UUID, start: date, end: date
) -> dict[str, Any]:
    rows = await db.execute(
        select(
            Transaction.date,
            Transaction.type,
            Transaction.amount_minor,
            Transaction.currency,
            Category.name,
        )
        .outerjoin(Category, Category.id == Transaction.category_id)
        .where(
            Transaction.user_id == user_id,
            Transaction.date >= datetime.combine(start, time()),
            Transaction.date < datetime.combine(end + timedelta(days=1), time()),
        )
    )
    per_ccy: dict[str, dict[str, Any]] = defaultdict(
        lambda: {
            "monthly": defaultdict(lambda: {"income": 0, "expense": 0}),
            "expense_by_category": defaultdict(int),
            "income_by_category": defaultdict(int),
            "category_monthly": defaultdict(lambda: defaultdict(int)),
            "expenses": [],
        }
    )
    count = 0
    for tdate, ttype, amount, ccy, cat in rows:
        if cat == OWN_ACCOUNTS:
            continue  # moving money between own accounts is neither income nor spending
        count += 1
        bucket = per_ccy[ccy]
        month = tdate.strftime("%Y-%m")
        category = cat or "Uncategorized"
        bucket["monthly"][month][ttype] += amount
        if ttype == "expense":
            bucket["expense_by_category"][category] += amount
            bucket["category_monthly"][category][month] += amount
            bucket["expenses"].append(amount)
        else:
            bucket["income_by_category"][category] += amount

    currencies: dict[str, Any] = {}
    for ccy in sorted(per_ccy):
        b = per_ccy[ccy]
        months = sorted(b["monthly"])
        total_income = sum(m["income"] for m in b["monthly"].values())
        total_expense = sum(m["expense"] for m in b["monthly"].values())
        mom = []
        for prev, cur in zip(months, months[1:], strict=False):
            p, c = b["monthly"][prev], b["monthly"][cur]
            mom.append(
                {
                    "month": cur,
                    "expense_change_pct": _pct_change(p["expense"], c["expense"]),
                    "income_change_pct": _pct_change(p["income"], c["income"]),
                }
            )
        category_changes = []
        if len(months) >= 2:
            prev, cur = months[-2], months[-1]
            for category, by_month in b["category_monthly"].items():
                old, new = by_month.get(prev, 0), by_month.get(cur, 0)
                if old != new:
                    category_changes.append(
                        {
                            "category": category,
                            "from_month": prev,
                            "to_month": cur,
                            "previous": _major(old),
                            "current": _major(new),
                            "change_pct": _pct_change(old, new),
                        }
                    )
            category_changes.sort(key=lambda c: abs(c["current"] - c["previous"]), reverse=True)
        currencies[ccy] = {
            "total_income": _major(total_income),
            "total_expense": _major(total_expense),
            "net": _major(total_income - total_expense),
            "monthly": [
                {
                    "month": m,
                    "income": _major(b["monthly"][m]["income"]),
                    "expense": _major(b["monthly"][m]["expense"]),
                }
                for m in months
            ],
            "expense_by_category": [
                {
                    "category": name,
                    "total": _major(total),
                    "share_pct": round(total / total_expense * 100, 1) if total_expense else 0,
                }
                for name, total in sorted(
                    b["expense_by_category"].items(), key=lambda kv: (-kv[1], kv[0])
                )
            ],
            "income_by_category": [
                {"category": name, "total": _major(total)}
                for name, total in sorted(
                    b["income_by_category"].items(), key=lambda kv: (-kv[1], kv[0])
                )
            ],
            "month_over_month": mom,
            "top_category_changes": category_changes[:5],
            "largest_expense_amounts": [_major(a) for a in sorted(b["expenses"], reverse=True)[:5]],
        }
    return {
        "period": {"from": start.isoformat(), "to": end.isoformat()},
        "transaction_count": count,
        "currencies": currencies,
    }


def hash_aggregates(aggregates: dict[str, Any]) -> str:
    return hashlib.sha256(
        json.dumps(aggregates, sort_keys=True, separators=(",", ":")).encode()
    ).hexdigest()


def normalize_question(question: str | None) -> str:
    return " ".join((question or "").split())


def build_prompt(aggregates: dict[str, Any], question: str) -> str:
    parts = [
        "Aggregated statistics (JSON):",
        json.dumps(aggregates, ensure_ascii=False, indent=1),
    ]
    if question:
        parts += ["", f"User question: {question}"]
    else:
        parts += ["", "The user did not ask a specific question; give a general analysis."]
    return "\n".join(parts)


async def analyze(
    db: AsyncSession,
    client: AIClient,
    user_id: uuid.UUID,
    start: date,
    end: date,
    question: str | None,
    force_refresh: bool,
) -> tuple[str, bool, datetime]:
    aggregates = await build_aggregates(db, user_id, start, end)
    q = normalize_question(question)
    data_hash = hash_aggregates(aggregates)
    cache_key = hashlib.sha256(
        f"{start.isoformat()}|{end.isoformat()}|{q.casefold()}|{data_hash}".encode()
    ).hexdigest()
    cached = await db.scalar(
        select(AiCache).where(AiCache.user_id == user_id, AiCache.cache_key == cache_key)
    )
    if cached is not None and not force_refresh:
        return cached.summary, True, cached.generated_at

    if aggregates["transaction_count"] == 0:
        summary = (
            "There are no transactions in the selected period yet, so there is nothing to "
            "analyze. Add or import some transactions and try again.\n\n"
            "_This is not financial advice._"
        )
    else:
        summary = await client.generate(SYSTEM_INSTRUCTION, build_prompt(aggregates, q))

    now = utcnow()
    if cached is None:
        db.add(
            AiCache(
                user_id=user_id,
                cache_key=cache_key,
                period_from=start,
                period_to=end,
                question=q,
                data_hash=data_hash,
                summary=summary,
                model=client.model,
                generated_at=now,
            )
        )
    else:
        cached.summary = summary
        cached.model = client.model
        cached.generated_at = now
    await db.commit()
    return summary, False, now
