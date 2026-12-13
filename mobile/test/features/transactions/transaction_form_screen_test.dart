import 'package:finco/core/di/providers.dart';
import 'package:finco/data/local/app_database.dart';
import 'package:finco/data/repositories/transaction_repository.dart';
import 'package:finco/features/transactions/application/transactions_filter_notifier.dart';
import 'package:finco/features/transactions/transaction_form_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockTransactionRepository extends Mock implements TransactionRepository {}

void main() {
  late MockTransactionRepository repo;

  setUpAll(() {
    registerFallbackValue(TransactionDraft(
      type: TransactionType.expense,
      amountMinor: 1,
      date: DateTime(2026),
    ));
  });

  setUp(() => repo = MockTransactionRepository());

  final categories = [
    CategoryEntry(
      id: 1,
      name: 'Food',
      type: TransactionType.expense,
      iconCodePoint: Icons.restaurant.codePoint,
      colorValue: Colors.orange.toARGB32(),
      excludeFromStats: false,
    ),
  ];

  Widget app({String? id}) => ProviderScope(
        overrides: [
          transactionRepositoryProvider.overrideWithValue(repo),
          transactionCategoriesProvider.overrideWith((ref, type) => Stream.value(categories)),
        ],
        child: MaterialApp(home: TransactionFormScreen(transactionId: id)),
      );

  testWidgets('empty amount shows a validation error and does not save', (tester) async {
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();

    expect(find.text('New transaction'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Add transaction'));
    await tester.pumpAndSettle();

    expect(find.text('Enter an amount'), findsOneWidget);
    verifyNever(() => repo.save(any()));
  });

  testWidgets('valid form saves through the repository', (tester) async {
    when(() => repo.save(any())).thenAnswer((_) async => 'new-id');

    await tester.pumpWidget(app());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Income'));
    await tester.pump();
    await tester.enterText(find.byKey(const Key('amountField')), '1234.5');
    await tester.enterText(find.byKey(const Key('descriptionField')), 'Freelance');
    await tester.tap(find.widgetWithText(FilledButton, 'Add transaction'));
    await tester.pumpAndSettle();

    final draft = verify(() => repo.save(captureAny())).captured.single as TransactionDraft;
    expect(draft.id, isNull);
    expect(draft.amountMinor, 123450);
    expect(draft.type, TransactionType.income);
    expect(draft.description, 'Freelance');
    expect(draft.source, TransactionSource.manual);
    expect(find.text('Transaction added'), findsOneWidget);
  });

  testWidgets('edit mode with unknown id shows "not found"', (tester) async {
    when(() => repo.getById('nope')).thenAnswer((_) async => null);

    await tester.pumpWidget(app(id: 'nope'));
    await tester.pumpAndSettle();

    expect(find.text('Transaction not found'), findsOneWidget);
    expect(find.byTooltip('Delete'), findsNothing);
  });

  testWidgets('edit mode pre-fills fields and shows read-only imported source', (tester) async {
    when(() => repo.getById('t1')).thenAnswer((_) async => TransactionEntry(
          id: 't1',
          type: TransactionType.expense,
          amountMinor: 99900,
          currency: 'KGS',
          categoryId: 1,
          description: 'Card payment',
          date: DateTime(2026, 11, 3),
          source: TransactionSource.imported,
          isSynced: false,
          createdAt: DateTime(2026, 11, 3),
          updatedAt: DateTime(2026, 11, 3),
        ));

    await tester.pumpWidget(app(id: 't1'));
    await tester.pumpAndSettle();

    expect(find.text('Edit transaction'), findsOneWidget);
    expect(find.text('999.00'), findsOneWidget);
    expect(find.text('Card payment'), findsOneWidget);
    expect(find.text('Food'), findsOneWidget);
    expect(find.text('Imported from bank statement'), findsOneWidget);
    expect(find.byTooltip('Delete'), findsOneWidget);
  });
}
