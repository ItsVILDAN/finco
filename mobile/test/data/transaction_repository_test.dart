import 'package:drift/native.dart';
import 'package:finco/data/local/app_database.dart';
import 'package:finco/data/repositories/transaction_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late TransactionRepository repo;
  late List<CategoryEntry> categories;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    repo = TransactionRepository(db);
    categories = await db.select(db.categories).get(); // seeded in onCreate
  });

  tearDown(() => db.close());

  CategoryEntry category(String name) => categories.firstWhere((c) => c.name == name);

  Future<String> add({
    TransactionType type = TransactionType.expense,
    int amount = 1000,
    String description = '',
    DateTime? date,
    int? categoryId,
  }) =>
      repo.save(TransactionDraft(
        type: type,
        amountMinor: amount,
        description: description,
        date: date ?? DateTime(2026, 12, 1, 12),
        categoryId: categoryId,
      ));

  Future<List<TransactionWithCategory>> list([TransactionFilter f = const TransactionFilter()]) =>
      repo.watchTransactions(filter: f).first;

  test('seeds default categories on create', () {
    expect(categories, isNotEmpty);
    expect(categories.map((c) => c.name), containsAll(['Food', 'Salary']));
  });

  test('save inserts a new transaction with generated id, joined category', () async {
    final food = category('Food');
    final id = await add(amount: 12345, description: 'Lunch', categoryId: food.id);

    final stored = await repo.getById(id);
    expect(stored, isNotNull);
    expect(stored!.amountMinor, 12345);
    expect(stored.description, 'Lunch');
    expect(stored.source, TransactionSource.manual);

    final all = await list();
    expect(all, hasLength(1));
    expect(all.single.category?.name, 'Food');
  });

  test('save with existing id updates instead of duplicating', () async {
    final id = await add(amount: 500, description: 'Taxi');
    await repo.save(TransactionDraft(
      id: id,
      type: TransactionType.income,
      amountMinor: 900,
      description: 'Refund',
      date: DateTime(2026, 12, 2),
    ));

    final all = await list();
    expect(all, hasLength(1));
    expect(all.single.transaction.type, TransactionType.income);
    expect(all.single.transaction.amountMinor, 900);
    expect(all.single.transaction.description, 'Refund');
  });

  test('filters by type, category, query and date range', () async {
    await add(type: TransactionType.income, amount: 100000, description: 'Salary Dec',
        date: DateTime(2026, 12, 5), categoryId: category('Salary').id);
    await add(description: 'Coffee shop', date: DateTime(2026, 12, 6),
        categoryId: category('Food').id);
    await add(description: 'Bus ticket', date: DateTime(2026, 11, 20),
        categoryId: category('Transport').id);

    expect(await list(const TransactionFilter(type: TransactionType.income)), hasLength(1));
    expect(await list(const TransactionFilter(type: TransactionType.expense)), hasLength(2));

    final byQuery = await list(const TransactionFilter(query: 'coffee'));
    expect(byQuery.single.transaction.description, 'Coffee shop');

    final byCategory = await list(TransactionFilter(categoryId: category('Transport').id));
    expect(byCategory.single.transaction.description, 'Bus ticket');

    final december = await list(
      TransactionFilter(from: DateTime(2026, 12, 1), to: DateTime(2027, 1, 1)),
    );
    expect(december.map((e) => e.transaction.description), ['Coffee shop', 'Salary Dec'],
        reason: 'newest first, November excluded');
  });

  test('upper date bound is exclusive', () async {
    await add(description: 'Midnight', date: DateTime(2026, 12, 2));
    final result = await list(
      TransactionFilter(from: DateTime(2026, 12, 1), to: DateTime(2026, 12, 2)),
    );
    expect(result, isEmpty);
  });

  test('delete removes the transaction and the stream reflects it', () async {
    final keep = await add(description: 'keep');
    final remove = await add(description: 'remove');

    final emissions = repo.watchTransactions().map((l) => l.length);
    final expectation = expectLater(emissions, emitsInOrder([2, 1]));
    await pumpEventQueue();
    await repo.delete(remove);
    await expectation;

    expect(await repo.getById(remove), isNull);
    expect(await repo.getById(keep), isNotNull);
  });
}
