import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/providers.dart';
import '../../../data/local/app_database.dart';
import '../../../data/repositories/transaction_repository.dart';

/// Holds the active [TransactionFilter] of the Transactions screen.
///
/// Search text is debounced here (not in the widget) so the behaviour is
/// unit-testable and the repository query only re-runs once typing pauses.
class TransactionsFilterNotifier extends Notifier<TransactionFilter> {
  static const searchDebounce = Duration(milliseconds: 300);

  Timer? _debounce;

  @override
  TransactionFilter build() {
    ref.onDispose(() => _debounce?.cancel());
    return const TransactionFilter();
  }

  /// Debounced: the query is applied [searchDebounce] after the last call.
  void setSearchText(String text) {
    _debounce?.cancel();
    _debounce = Timer(searchDebounce, () => _applyQuery(text));
  }

  /// Applies the query immediately (e.g. when the field is cleared).
  void setSearchTextNow(String text) {
    _debounce?.cancel();
    _applyQuery(text);
  }

  void _applyQuery(String text) {
    final query = text.trim();
    if (query != state.query) state = state.copyWith(query: query);
  }

  /// Changing the type resets the category, because categories are typed.
  void setType(TransactionType? type) {
    if (type == state.type) return;
    state = state.copyWith(type: () => type, categoryId: () => null);
  }

  void setCategory(int? categoryId) => state = state.copyWith(categoryId: () => categoryId);

  /// [start] and [end] are inclusive calendar days (as returned by a date
  /// range picker); stored as `[start 00:00, end+1 00:00)`.
  void setDateRange(DateTime? start, DateTime? end) {
    state = state.copyWith(
      from: () => start == null ? null : DateTime(start.year, start.month, start.day),
      to: () => end == null ? null : DateTime(end.year, end.month, end.day + 1),
    );
  }

  /// Clears every filter including the search text.
  void clear() {
    _debounce?.cancel();
    state = const TransactionFilter();
  }
}

final transactionsFilterProvider =
    NotifierProvider<TransactionsFilterNotifier, TransactionFilter>(TransactionsFilterNotifier.new);

/// Transactions matching [transactionsFilterProvider], newest first, live from Drift.
final filteredTransactionsProvider = StreamProvider.autoDispose<List<TransactionWithCategory>>(
  (ref) {
    final filter = ref.watch(transactionsFilterProvider);
    return ref.watch(transactionRepositoryProvider).watchTransactions(filter: filter);
  },
  retry: (_, _) => null,
);

/// Categories, optionally restricted to one [TransactionType] (null = all).
final transactionCategoriesProvider =
    StreamProvider.autoDispose.family<List<CategoryEntry>, TransactionType?>(
  (ref, type) => ref.watch(categoryRepositoryProvider).watchCategories(type: type),
  retry: (_, _) => null,
);
