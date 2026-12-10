import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/providers.dart';
import '../../../core/utils/money.dart';
import '../../../data/local/app_database.dart';
import '../../../data/repositories/transaction_repository.dart';

class TransactionNotFoundException implements Exception {
  const TransactionNotFoundException(this.id);
  final String id;

  @override
  String toString() => 'Transaction $id was not found. It may have been deleted.';
}

class InvalidAmountException implements Exception {
  const InvalidAmountException();

  @override
  String toString() => 'Enter a valid amount greater than zero.';
}

/// Editable values of the add/edit transaction form.
class TransactionFormState {
  const TransactionFormState({
    this.id,
    required this.type,
    this.amountText = '',
    this.categoryId,
    required this.date,
    this.description = '',
    this.currency = 'KGS',
    this.source = TransactionSource.manual,
    this.saveStatus = const AsyncData<void>(null),
  });

  factory TransactionFormState.fromEntry(TransactionEntry e) => TransactionFormState(
        id: e.id,
        type: e.type,
        amountText: (e.amountMinor / 100).toStringAsFixed(2),
        categoryId: e.categoryId,
        date: e.date,
        description: e.description,
        currency: e.currency,
        source: e.source,
      );

  /// Null while creating a new transaction.
  final String? id;
  final TransactionType type;
  final String amountText;
  final int? categoryId;
  final DateTime date;
  final String description;
  final String currency;
  final TransactionSource source;

  /// Status of the last save / delete: data(null) = idle or done.
  final AsyncValue<void> saveStatus;

  bool get isEditing => id != null;
  bool get isBusy => saveStatus.isLoading;

  TransactionFormState copyWith({
    TransactionType? type,
    String? amountText,
    int? Function()? categoryId,
    DateTime? date,
    String? description,
    AsyncValue<void>? saveStatus,
  }) =>
      TransactionFormState(
        id: id,
        type: type ?? this.type,
        amountText: amountText ?? this.amountText,
        categoryId: categoryId != null ? categoryId() : this.categoryId,
        date: date ?? this.date,
        description: description ?? this.description,
        currency: currency,
        source: source,
        saveStatus: saveStatus ?? this.saveStatus,
      );
}

/// Form state for a new transaction (`arg == null`) or for editing the
/// transaction with id `arg`. Loading errors (e.g. [TransactionNotFoundException])
/// surface as the provider's AsyncError; save/delete status lives in
/// [TransactionFormState.saveStatus].
class TransactionFormNotifier extends AsyncNotifier<TransactionFormState> {
  TransactionFormNotifier(this.transactionId);

  final String? transactionId;

  TransactionRepository get _repository => ref.read(transactionRepositoryProvider);

  @override
  Future<TransactionFormState> build() async {
    final id = transactionId;
    if (id == null) {
      return TransactionFormState(type: TransactionType.expense, date: DateTime.now());
    }
    final entry = await ref.watch(transactionRepositoryProvider).getById(id);
    if (entry == null) throw TransactionNotFoundException(id);
    return TransactionFormState.fromEntry(entry);
  }

  void _update(TransactionFormState Function(TransactionFormState s) change) {
    final current = state.value;
    if (current == null || current.isBusy) return;
    state = AsyncData(change(current));
  }

  /// Switching type clears the category (categories are income- or expense-only).
  void setType(TransactionType type) => _update(
        (s) => s.type == type ? s : s.copyWith(type: type, categoryId: () => null),
      );

  void setAmountText(String text) => _update((s) => s.copyWith(amountText: text));

  void setCategory(int? categoryId) => _update((s) => s.copyWith(categoryId: () => categoryId));

  /// Keeps the original time of day; only the calendar date changes.
  void setDate(DateTime day) => _update((s) => s.copyWith(
        date: DateTime(day.year, day.month, day.day, s.date.hour, s.date.minute, s.date.second),
      ));

  void setDescription(String text) => _update((s) => s.copyWith(description: text));

  /// Validates and persists. Returns the saved id, or null on failure
  /// (the reason is in `saveStatus`).
  Future<String?> save() async {
    final form = state.value;
    if (form == null || form.isBusy) return null;

    final amountMinor = parseMoneyToMinor(form.amountText);
    if (amountMinor == null) {
      state = AsyncData(form.copyWith(
        saveStatus: AsyncError<void>(const InvalidAmountException(), StackTrace.current),
      ));
      return null;
    }

    state = AsyncData(form.copyWith(saveStatus: const AsyncLoading<void>()));
    try {
      final id = await _repository.save(TransactionDraft(
        id: form.id,
        type: form.type,
        amountMinor: amountMinor,
        currency: form.currency,
        categoryId: form.categoryId,
        description: form.description.trim(),
        date: form.date,
        source: form.source,
      ));
      if (ref.mounted) state = AsyncData(form.copyWith(saveStatus: const AsyncData<void>(null)));
      return id;
    } catch (e, st) {
      if (ref.mounted) state = AsyncData(form.copyWith(saveStatus: AsyncError<void>(e, st)));
      return null;
    }
  }

  /// Deletes the edited transaction and returns the removed row (for undo).
  Future<TransactionEntry?> delete() async {
    final form = state.value;
    final id = form?.id;
    if (form == null || id == null || form.isBusy) return null;

    state = AsyncData(form.copyWith(saveStatus: const AsyncLoading<void>()));
    try {
      final entry = await _repository.getById(id);
      await _repository.delete(id);
      if (ref.mounted) state = AsyncData(form.copyWith(saveStatus: const AsyncData<void>(null)));
      return entry;
    } catch (e, st) {
      if (ref.mounted) state = AsyncData(form.copyWith(saveStatus: AsyncError<void>(e, st)));
      return null;
    }
  }
}

final transactionFormProvider = AsyncNotifierProvider.autoDispose
    .family<TransactionFormNotifier, TransactionFormState, String?>(
  TransactionFormNotifier.new,
  retry: (_, _) => null,
);
