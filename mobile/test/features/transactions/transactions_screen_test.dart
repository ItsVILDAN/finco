import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:finco/core/di/providers.dart';
import 'package:finco/data/local/app_database.dart';
import 'package:finco/data/repositories/transaction_repository.dart';
import 'package:finco/features/transactions/application/transactions_filter_notifier.dart';
import 'package:finco/features/transactions/transactions_screen.dart';
import 'package:finco/features/transactions/widgets/transaction_visuals.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

TransactionWithCategory _tx({
  required String id,
  required String description,
  required int amount,
  required TransactionType type,
  required DateTime date,
  CategoryEntry? category,
}) =>
    TransactionWithCategory(
      TransactionEntry(
        id: id,
        type: type,
        amountMinor: amount,
        currency: 'KGS',
        categoryId: category?.id,
        description: description,
        date: date,
        source: TransactionSource.manual,
        isSynced: false,
        createdAt: date,
        updatedAt: date,
      ),
      category,
    );

Widget _app(List<dynamic> overrides) => ProviderScope(
      overrides: [...overrides],
      child: const MaterialApp(home: TransactionsScreen()),
    );

void main() {
  final food = CategoryEntry(
    id: 1,
    name: 'Food',
    type: TransactionType.expense,
    iconCodePoint: Icons.restaurant.codePoint,
    colorValue: Colors.orange.toARGB32(),
    excludeFromStats: false,
  );

  testWidgets('renders transactions grouped by day with signed amounts', (tester) async {
    final items = [
      _tx(id: '1', description: 'Salary', amount: 5000000, type: TransactionType.income,
          date: DateTime(2026, 3, 2, 10)),
      _tx(id: '2', description: 'Groceries', amount: 123456, type: TransactionType.expense,
          date: DateTime(2026, 3, 1, 9), category: food),
    ];
    await tester.pumpWidget(_app([
      filteredTransactionsProvider.overrideWith((ref) => Stream.value(items)),
    ]));
    await tester.pumpAndSettle();

    expect(find.text('Salary'), findsOneWidget);
    expect(find.text('Groceries'), findsOneWidget);
    expect(find.text('Food'), findsOneWidget); // category subtitle
    expect(find.text('+50,000.00 KGS'), findsWidgets);
    expect(find.text('−1,234.56 KGS'), findsWidgets);
    expect(find.text(formatDayHeader(DateTime(2026, 3, 2))), findsOneWidget);
    expect(find.text(formatDayHeader(DateTime(2026, 3, 1))), findsOneWidget);
    expect(find.byTooltip('Import statement'), findsOneWidget);
    expect(find.byTooltip('Add transaction'), findsOneWidget);
  });

  testWidgets('shows "no transactions yet" when the list is empty', (tester) async {
    await tester.pumpWidget(_app([
      filteredTransactionsProvider.overrideWith((ref) => Stream.value(const [])),
    ]));
    await tester.pumpAndSettle();

    expect(find.text('No transactions yet'), findsOneWidget);
    expect(find.text('No results'), findsNothing);
  });

  testWidgets('debounced search against a real in-memory DB shows "no results" state',
      (tester) async {
    // closeStreamsSynchronously avoids Drift's stream-cleanup timer in fake async.
    final db = AppDatabase(
      DatabaseConnection(NativeDatabase.memory(), closeStreamsSynchronously: true),
    );
    final repo = TransactionRepository(db);
    await repo.save(TransactionDraft(
        type: TransactionType.expense, amountMinor: 250, description: 'Coffee',
        date: DateTime(2026, 12, 1)));
    await repo.save(TransactionDraft(
        type: TransactionType.expense, amountMinor: 900, description: 'Taxi',
        date: DateTime(2026, 12, 2)));

    // Drift work completes via microtasks/zero timers; pump a few frames
    // instead of pumpAndSettle (the loading spinner never "settles").
    Future<void> settle() async {
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 20));
      }
    }

    await tester.pumpWidget(_app([appDatabaseProvider.overrideWithValue(db)]));
    await settle();
    expect(find.text('Coffee'), findsOneWidget);
    expect(find.text('Taxi'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'cof');
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Taxi'), findsOneWidget, reason: 'still debouncing');
    await tester.pump(TransactionsFilterNotifier.searchDebounce);
    await settle();
    expect(find.text('Taxi'), findsNothing);
    expect(find.text('Coffee'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pump(TransactionsFilterNotifier.searchDebounce);
    await settle();
    expect(find.text('No results'), findsOneWidget);

    // Unmount so Drift stream subscriptions are cancelled before closing.
    await tester.pumpWidget(const SizedBox());
    await db.close();
    await tester.pump(const Duration(milliseconds: 100));
  });
}
