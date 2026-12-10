import 'package:drift/native.dart';
import 'package:finco/core/di/providers.dart';
import 'package:finco/data/local/app_database.dart';
import 'package:finco/data/repositories/transaction_repository.dart';
import 'package:finco/features/transactions/application/transaction_form_notifier.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late ProviderContainer container;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    container = ProviderContainer.test(overrides: [appDatabaseProvider.overrideWithValue(db)]);
  });

  tearDown(() => db.close());

  Future<TransactionFormNotifier> open(String? id) async {
    container.listen(transactionFormProvider(id), (_, _) {});
    await container.read(transactionFormProvider(id).future);
    return container.read(transactionFormProvider(id).notifier);
  }

  test('new transaction: invalid amount is rejected, valid one is saved', () async {
    final form = await open(null);
    expect(container.read(transactionFormProvider(null)).value!.isEditing, isFalse);

    form.setAmountText('abc');
    expect(await form.save(), isNull);
    expect(
      container.read(transactionFormProvider(null)).value!.saveStatus.error,
      isA<InvalidAmountException>(),
    );

    form
      ..setType(TransactionType.income)
      ..setAmountText('1 250,50')
      ..setDescription('  Bonus  ');
    final id = await form.save();
    expect(id, isNotNull);

    final saved = await TransactionRepository(db).getById(id!);
    expect(saved!.amountMinor, 125050);
    expect(saved.type, TransactionType.income);
    expect(saved.description, 'Bonus');
    expect(container.read(transactionFormProvider(null)).value!.saveStatus.hasError, isFalse);
  });

  test('edit mode loads the transaction, keeps source, and updates it', () async {
    final repo = TransactionRepository(db);
    final id = await repo.save(TransactionDraft(
      type: TransactionType.expense,
      amountMinor: 4200,
      description: 'Imported row',
      date: DateTime(2026, 11, 3, 14, 30),
      source: TransactionSource.imported,
    ));

    final form = await open(id);
    final loaded = container.read(transactionFormProvider(id)).value!;
    expect(loaded.isEditing, isTrue);
    expect(loaded.amountText, '42.00');
    expect(loaded.source, TransactionSource.imported);

    form
      ..setAmountText('50')
      ..setDate(DateTime(2026, 11, 5));
    await form.save();

    final updated = await repo.getById(id);
    expect(updated!.amountMinor, 5000);
    expect(updated.source, TransactionSource.imported);
    expect(updated.date, DateTime(2026, 11, 5, 14, 30), reason: 'time of day preserved');
  });

  test('unknown id surfaces TransactionNotFoundException', () async {
    final sub = container.listen(transactionFormProvider('missing'), (_, _) {});
    await expectLater(
      container.read(transactionFormProvider('missing').future),
      throwsA(isA<TransactionNotFoundException>()),
    );
    expect(sub.read().hasError, isTrue);
  });

  test('delete removes the edited transaction and returns it', () async {
    final repo = TransactionRepository(db);
    final id = await repo.save(TransactionDraft(
      type: TransactionType.expense,
      amountMinor: 100,
      date: DateTime(2026, 12, 1),
    ));

    final form = await open(id);
    final removed = await form.delete();
    expect(removed?.id, id);
    expect(await repo.getById(id), isNull);
  });
}
