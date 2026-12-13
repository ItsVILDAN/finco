enum TransactionType { income, expense }

/// Where a transaction came from. (`import` is a Dart keyword, hence `imported`.)
enum TransactionSource { manual, imported }

/// Small helpers so call sites read `type.isIncome` / `type.sign` instead of
/// comparing enum values by hand.
extension TransactionTypeX on TransactionType {
  bool get isIncome => this == TransactionType.income;

  /// +1 for income, -1 for expense: multiply a positive amount by it.
  int get sign => isIncome ? 1 : -1;

  /// Human-readable name, also used in screen-reader labels.
  String get label => isIncome ? 'Income' : 'Expense';
}
