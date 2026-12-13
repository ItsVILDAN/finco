import 'package:drift/drift.dart';
import 'package:flutter/material.dart' show Colors, Icons;

import '../local/app_database.dart';
import 'transaction_repository.dart' show TransactionWithCategory;

/// Half-open date interval `[from, to)`.
class DateRange {
  const DateRange(this.from, this.to);

  /// Inclusive lower bound.
  final DateTime from;

  /// Exclusive upper bound.
  final DateTime to;

  /// The calendar month containing [date] (local time).
  factory DateRange.month(DateTime date) =>
      DateRange(DateTime(date.year, date.month), DateTime(date.year, date.month + 1));

  /// The calendar year containing [date] (local time).
  factory DateRange.year(DateTime date) => DateRange(DateTime(date.year), DateTime(date.year + 1));

  @override
  bool operator ==(Object other) => other is DateRange && other.from == from && other.to == to;

  @override
  int get hashCode => Object.hash(from, to);

  @override
  String toString() => 'DateRange($from, $to)';
}

/// Income and expense totals (positive minor units).
class PeriodTotals {
  const PeriodTotals({this.incomeMinor = 0, this.expenseMinor = 0});

  final int incomeMinor;
  final int expenseMinor;

  int get netMinor => incomeMinor - expenseMinor;

  @override
  bool operator ==(Object other) =>
      other is PeriodTotals && other.incomeMinor == incomeMinor && other.expenseMinor == expenseMinor;

  @override
  int get hashCode => Object.hash(incomeMinor, expenseMinor);

  @override
  String toString() => 'PeriodTotals(income: $incomeMinor, expense: $expenseMinor)';
}

/// Totals for one calendar month; [month] is the first day of that month.
class MonthlyTotals {
  const MonthlyTotals({required this.month, this.incomeMinor = 0, this.expenseMinor = 0});

  final DateTime month;
  final int incomeMinor;
  final int expenseMinor;

  @override
  String toString() => 'MonthlyTotals($month, income: $incomeMinor, expense: $expenseMinor)';
}

/// Sum of expenses for one category. [categoryId] is null for uncategorised rows.
class CategoryTotal {
  const CategoryTotal({
    required this.categoryId,
    required this.name,
    required this.iconCodePoint,
    required this.colorValue,
    required this.amountMinor,
  });

  final int? categoryId;
  final String name;
  final int iconCodePoint;
  final int colorValue;
  final int amountMinor;
}

/// Read-only, reactive aggregates over the local Drift database.
/// Every stream re-emits whenever the `transactions` (or `categories`) table changes.
class AnalyticsRepository {
  AnalyticsRepository(this._db);

  final AppDatabase _db;

  /// Fallback for transactions without a category.
  static const uncategorizedName = 'Uncategorized';
  static final uncategorizedIcon = Icons.help_outline.codePoint;
  static final uncategorizedColor = Colors.grey.toARGB32();

  /// All-time balance: income − expense.
  /// Includes own-account moves: they change the balance even though they are
  /// neither income nor spending.
  Stream<int> watchBalance() => _watchTotals(null, countedOnly: false).map((t) => t.netMinor);

  /// Income/expense totals for [range].
  Stream<PeriodTotals> watchTotals(DateRange range) => _watchTotals(range, countedOnly: true);

  Stream<PeriodTotals> _watchTotals(DateRange? range, {required bool countedOnly}) {
    final t = _db.transactions;
    final c = _db.categories;
    final total = t.amountMinor.sum();
    final q = _db.selectOnly(t).join([leftOuterJoin(c, c.id.equalsExp(t.categoryId))])
      ..addColumns([t.type, total])
      ..groupBy([t.type]);
    final filters = [
      if (range != null) _inRange(range),
      if (countedOnly) _counted,
    ];
    if (filters.isNotEmpty) q.where(filters.reduce((a, b) => a & b));
    return q.watch().map((rows) {
      var income = 0, expense = 0;
      for (final row in rows) {
        final value = row.read(total) ?? 0;
        switch (row.readWithConverter<TransactionType?, String>(t.type)) {
          case TransactionType.income:
            income += value;
          case TransactionType.expense:
            expense += value;
          case null:
            break;
        }
      }
      return PeriodTotals(incomeMinor: income, expenseMinor: expense);
    });
  }

  /// Monthly totals for the [months] calendar months ending with the month of
  /// [endMonth] (inclusive), oldest first. Months without data are zero-filled.
  Stream<List<MonthlyTotals>> watchMonthlySeries({required DateTime endMonth, int months = 6}) {
    assert(months > 0);
    final first = DateTime(endMonth.year, endMonth.month - months + 1);
    final end = DateTime(endMonth.year, endMonth.month + 1);
    final t = _db.transactions;
    final c = _db.categories;
    // Dates are stored as unix seconds; bucket them by *local* month in SQL.
    // Columns are qualified: both tables have a `type` column.
    final tt = t.actualTableName, ct = c.actualTableName;
    return _db
        .customSelect(
          "SELECT strftime('%Y-%m', $tt.${t.date.name}, 'unixepoch', 'localtime') AS ym, "
          '$tt.${t.type.name} AS tx_type, SUM($tt.${t.amountMinor.name}) AS total '
          'FROM $tt '
          'LEFT JOIN $ct ON $ct.${c.id.name} = $tt.${t.categoryId.name} '
          'WHERE $tt.${t.date.name} >= ? AND $tt.${t.date.name} < ? '
          'AND COALESCE($ct.${c.excludeFromStats.name}, 0) = 0 '
          'GROUP BY ym, tx_type',
          variables: [Variable<DateTime>(first), Variable<DateTime>(end)],
          readsFrom: {t, c},
        )
        .watch()
        .map((rows) {
      final income = <String, int>{};
      final expense = <String, int>{};
      for (final row in rows) {
        final key = row.read<String>('ym');
        final total = row.read<int>('total');
        if (row.read<String>('tx_type') == TransactionType.income.name) {
          income[key] = (income[key] ?? 0) + total;
        } else {
          expense[key] = (expense[key] ?? 0) + total;
        }
      }
      return [
        for (var i = 0; i < months; i++)
          () {
            final month = DateTime(first.year, first.month + i);
            final key = '${month.year.toString().padLeft(4, '0')}-${month.month.toString().padLeft(2, '0')}';
            return MonthlyTotals(
              month: month,
              incomeMinor: income[key] ?? 0,
              expenseMinor: expense[key] ?? 0,
            );
          }(),
      ];
    });
  }

  /// Expense totals per category in [range], largest first.
  Stream<List<CategoryTotal>> watchExpensesByCategory(DateRange range) {
    final t = _db.transactions;
    final c = _db.categories;
    final total = t.amountMinor.sum();
    final q = _db.selectOnly(t).join([leftOuterJoin(c, c.id.equalsExp(t.categoryId))])
      ..addColumns([t.categoryId, c.name, c.iconCodePoint, c.colorValue, total])
      ..where(t.type.equalsValue(TransactionType.expense) & _inRange(range) & _counted)
      ..groupBy([t.categoryId])
      ..orderBy([OrderingTerm.desc(total)]);
    return q.watch().map((rows) => [
          for (final row in rows)
            CategoryTotal(
              categoryId: row.read(t.categoryId),
              name: row.read(c.name) ?? uncategorizedName,
              iconCodePoint: row.read(c.iconCodePoint) ?? uncategorizedIcon,
              colorValue: row.read(c.colorValue) ?? uncategorizedColor,
              amountMinor: row.read(total) ?? 0,
            ),
        ]);
  }

  /// The [limit] largest transactions in [range] (optionally only of [type]).
  Stream<List<TransactionWithCategory>> watchLargestTransactions(
    DateRange range, {
    int limit = 5,
    TransactionType? type = TransactionType.expense,
  }) {
    final t = _db.transactions;
    final c = _db.categories;
    final q = _db.select(t).join([leftOuterJoin(c, c.id.equalsExp(t.categoryId))])
      ..where(type == null ? _inRange(range) & _counted : _inRange(range) & _counted & t.type.equalsValue(type))
      ..orderBy([OrderingTerm.desc(t.amountMinor), OrderingTerm.desc(t.date)])
      ..limit(limit);
    return q.watch().map((rows) => [
          for (final row in rows)
            TransactionWithCategory(row.readTable(t), row.readTableOrNull(c)),
        ]);
  }

  /// Transactions that count as income/spending: uncategorized, or in a category
  /// not excluded from stats (e.g. not "Own accounts"). Requires a join on categories.
  Expression<bool> get _counted =>
      _db.categories.excludeFromStats.isNull() | _db.categories.excludeFromStats.equals(false);

  Expression<bool> _inRange(DateRange range) =>
      _db.transactions.date.isBiggerOrEqualValue(range.from) &
      _db.transactions.date.isSmallerThanValue(range.to);
}
