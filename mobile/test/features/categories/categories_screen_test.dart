import 'package:finco/data/local/app_database.dart';
import 'package:finco/features/categories/categories_screen.dart';
import 'package:finco/features/transactions/application/transactions_filter_notifier.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

CategoryEntry _cat(int id, String name, TransactionType type, {bool excluded = false}) =>
    CategoryEntry(
      id: id,
      name: name,
      type: type,
      iconCodePoint: Icons.restaurant.codePoint,
      colorValue: 0xFFFF9800,
      excludeFromStats: excluded,
    );

Widget _app(Stream<List<CategoryEntry>> Function() stream) => ProviderScope(
      overrides: [transactionCategoriesProvider(null).overrideWith((ref) => stream())],
      child: const MaterialApp(home: CategoriesScreen()),
    );

void main() {
  testWidgets('shows categories in a grid', (tester) async {
    await tester.pumpWidget(_app(() => Stream.value([
          _cat(1, 'Food', TransactionType.expense),
          _cat(2, 'Salary', TransactionType.income),
          _cat(3, 'Own accounts', TransactionType.expense, excluded: true),
        ])));
    await tester.pumpAndSettle();

    expect(find.byType(GridView), findsOneWidget);
    expect(find.text('Food'), findsOneWidget);
    expect(find.text('Salary'), findsOneWidget);
    expect(find.text('Not counted in stats'), findsOneWidget);
  });

  testWidgets('error state offers retry', (tester) async {
    await tester.pumpWidget(_app(() => Stream.error(Exception('db closed'))));
    await tester.pumpAndSettle();

    expect(find.text('Could not load categories'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
  });
}
