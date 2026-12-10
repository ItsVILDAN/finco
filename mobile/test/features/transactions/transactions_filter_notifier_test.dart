import 'package:finco/core/di/providers.dart';
import 'package:finco/data/local/app_database.dart';
import 'package:finco/data/repositories/transaction_repository.dart';
import 'package:finco/features/transactions/application/transactions_filter_notifier.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockTransactionRepository extends Mock implements TransactionRepository {}

void main() {
  setUpAll(() => registerFallbackValue(const TransactionFilter()));

  group('TransactionsFilterNotifier', () {
    late ProviderContainer container;

    setUp(() => container = ProviderContainer.test());

    TransactionsFilterNotifier notifier() => container.read(transactionsFilterProvider.notifier);
    TransactionFilter state() => container.read(transactionsFilterProvider);

    test('search text is debounced by 300 ms', () async {
      notifier().setSearchText('co');
      notifier().setSearchText('coffee ');
      expect(state().query, '', reason: 'not applied while typing');

      await Future<void>.delayed(const Duration(milliseconds: 150));
      expect(state().query, '');

      await Future<void>.delayed(TransactionsFilterNotifier.searchDebounce);
      expect(state().query, 'coffee', reason: 'last value, trimmed');
    });

    test('changing type clears category; date range end becomes exclusive', () {
      notifier().setType(TransactionType.expense);
      notifier().setCategory(3);
      expect(state().categoryId, 3);

      notifier().setType(TransactionType.income);
      expect(state().type, TransactionType.income);
      expect(state().categoryId, isNull);

      notifier().setDateRange(DateTime(2026, 12, 1, 15), DateTime(2026, 12, 10, 9));
      expect(state().from, DateTime(2026, 12, 1));
      expect(state().to, DateTime(2026, 12, 11));

      notifier().clear();
      expect(state().isEmpty, isTrue);
    });
  });

  test('filteredTransactionsProvider queries the repository with the current filter', () async {
    final repo = MockTransactionRepository();
    when(() => repo.watchTransactions(filter: any(named: 'filter')))
        .thenAnswer((_) => Stream.value(const []));

    final container = ProviderContainer.test(
      overrides: [transactionRepositoryProvider.overrideWithValue(repo)],
    );
    container.listen(filteredTransactionsProvider, (_, _) {});

    await container.read(filteredTransactionsProvider.future);
    container.read(transactionsFilterProvider.notifier).setType(TransactionType.expense);
    await container.read(filteredTransactionsProvider.future);

    final filters = verify(() => repo.watchTransactions(filter: captureAny(named: 'filter')))
        .captured
        .cast<TransactionFilter>();
    expect(filters.first.isEmpty, isTrue);
    expect(filters.last.type, TransactionType.expense);
  });
}
