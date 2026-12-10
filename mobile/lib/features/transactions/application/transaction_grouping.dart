import '../../../data/local/app_database.dart';
import '../../../data/repositories/transaction_repository.dart';

/// Positive for income, negative for expense.
int signedAmountMinor(TransactionEntry t) =>
    t.type == TransactionType.income ? t.amountMinor : -t.amountMinor;

class TransactionDayGroup {
  const TransactionDayGroup(this.day, this.items);

  /// Local calendar day (time stripped).
  final DateTime day;
  final List<TransactionWithCategory> items;

  /// Net total of the day, or null when the day mixes currencies.
  int? get netMinor {
    final currencies = items.map((e) => e.transaction.currency).toSet();
    if (currencies.length != 1) return null;
    return items.fold<int>(0, (sum, e) => sum + signedAmountMinor(e.transaction));
  }

  String get currency => items.first.transaction.currency;
}

/// Groups an already date-sorted list into consecutive calendar days,
/// preserving order.
List<TransactionDayGroup> groupTransactionsByDay(List<TransactionWithCategory> items) {
  final groups = <TransactionDayGroup>[];
  for (final item in items) {
    final d = item.transaction.date.toLocal();
    final day = DateTime(d.year, d.month, d.day);
    if (groups.isNotEmpty && groups.last.day == day) {
      groups.last.items.add(item);
    } else {
      groups.add(TransactionDayGroup(day, [item]));
    }
  }
  return groups;
}
