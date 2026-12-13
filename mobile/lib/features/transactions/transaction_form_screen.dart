import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/money.dart';
import '../../data/local/app_database.dart';
import 'application/transaction_actions.dart';
import 'application/transaction_form_notifier.dart';
import 'application/transactions_filter_notifier.dart';
import 'widgets/status_view.dart';
import 'widgets/transaction_visuals.dart';

/// Add (`transactionId == null`) or edit a transaction.
class TransactionFormScreen extends ConsumerWidget {
  const TransactionFormScreen({super.key, this.transactionId, this.heroCategory});

  final String? transactionId;

  /// Category of the opened transaction, passed by the list so the [Hero]
  /// avatar can be built before the transaction itself has loaded.
  final CategoryEntry? heroCategory;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = transactionFormProvider(transactionId);
    final form = ref.watch(provider);
    final isEditing = transactionId != null;
    final busy = form.value?.isBusy ?? false;

    return Scaffold(
      appBar: AppBar(
        title: isEditing
            ? Row(
                children: [
                  Hero(
                    tag: transactionHeroTag(transactionId!),
                    child: CategoryAvatar(category: heroCategory, radius: 18),
                  ),
                  const SizedBox(width: 12),
                  const Flexible(child: Text('Edit transaction')),
                ],
              )
            : const Text('New transaction'),
        actions: [
          if (isEditing && form.hasValue)
            IconButton(
              icon: const Icon(Icons.delete_outline),
              tooltip: 'Delete',
              onPressed: busy ? null : () => _delete(context, ref),
            ),
        ],
      ),
      body: form.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => StatusView(
          icon: e is TransactionNotFoundException ? Icons.search_off : Icons.error_outline,
          title: e is TransactionNotFoundException
              ? 'Transaction not found'
              : 'Could not load transaction',
          message: '$e',
          action: FilledButton.tonal(
            onPressed: () => Navigator.of(context).maybePop(),
            child: const Text('Go back'),
          ),
        ),
        data: (initial) => _TransactionForm(transactionId: transactionId, initial: initial),
      ),
    );
  }

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.delete_outline),
        title: const Text('Delete transaction?'),
        content: const Text('This transaction will be removed from your history.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    final actions = ref.read(transactionActionsProvider);
    final removed = await ref.read(transactionFormProvider(transactionId).notifier).delete();
    if (removed == null || !context.mounted) return;

    Navigator.of(context).maybePop();
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: const Text('Transaction deleted'),
        persist: false,
        action: SnackBarAction(label: 'Undo', onPressed: () => actions.restore(removed)),
      ));
  }
}

class _TransactionForm extends ConsumerStatefulWidget {
  const _TransactionForm({required this.transactionId, required this.initial});

  final String? transactionId;
  final TransactionFormState initial;

  @override
  ConsumerState<_TransactionForm> createState() => _TransactionFormState();
}

class _TransactionFormState extends ConsumerState<_TransactionForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _amount;
  late final TextEditingController _description;

  TransactionFormNotifier get _notifier =>
      ref.read(transactionFormProvider(widget.transactionId).notifier);

  @override
  void initState() {
    super.initState();
    _amount = TextEditingController(text: widget.initial.amountText);
    _description = TextEditingController(text: widget.initial.description);
  }

  @override
  void dispose() {
    _amount.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _pickDate(DateTime current) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year + 1, 12, 31),
    );
    if (picked != null) _notifier.setDate(picked);
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final id = await _notifier.save();
    if (id == null) return; // Error is rendered from saveStatus.
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(widget.initial.isEditing ? 'Transaction updated' : 'Transaction added'),
      ));
    navigator.maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final provider = transactionFormProvider(widget.transactionId);
    final state = ref.watch(provider).value ?? widget.initial;
    final theme = Theme.of(context);
    final busy = state.isBusy;
    final saveError = state.saveStatus.error;

    return Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          SegmentedButton<TransactionType>(
            segments: const [
              ButtonSegment(
                value: TransactionType.expense,
                label: Text('Expense'),
                icon: Icon(Icons.arrow_upward),
              ),
              ButtonSegment(
                value: TransactionType.income,
                label: Text('Income'),
                icon: Icon(Icons.arrow_downward),
              ),
            ],
            selected: {state.type},
            onSelectionChanged: busy ? null : (s) => _notifier.setType(s.first),
          ),
          const SizedBox(height: 20),
          TextFormField(
            key: const Key('amountField'),
            controller: _amount,
            enabled: !busy,
            autofocus: !state.isEditing,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,\s]'))],
            textInputAction: TextInputAction.next,
            style: theme.textTheme.headlineSmall?.copyWith(color: amountColor(context, state.type)),
            decoration: InputDecoration(
              labelText: 'Amount',
              prefixIcon: Icon(
                state.type == TransactionType.income ? Icons.add : Icons.remove,
                color: amountColor(context, state.type),
              ),
              suffixText: state.currency,
            ),
            onChanged: _notifier.setAmountText,
            validator: (v) {
              if (v == null || v.trim().isEmpty) return 'Enter an amount';
              if (parseMoneyToMinor(v) == null) return 'Enter a valid amount greater than zero';
              return null;
            },
          ),
          const SizedBox(height: 16),
          _CategoryField(
            type: state.type,
            categoryId: state.categoryId,
            enabled: !busy,
            onChanged: _notifier.setCategory,
          ),
          const SizedBox(height: 16),
          InkWell(
            borderRadius: BorderRadius.circular(4),
            onTap: busy ? null : () => _pickDate(state.date),
            child: InputDecorator(
              decoration: const InputDecoration(
                labelText: 'Date',
                prefixIcon: Icon(Icons.calendar_today_outlined),
              ),
              child: Text(formatDayHeader(state.date)),
            ),
          ),
          const SizedBox(height: 16),
          TextFormField(
            key: const Key('descriptionField'),
            controller: _description,
            enabled: !busy,
            maxLength: 200,
            minLines: 1,
            maxLines: 3,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Description',
              prefixIcon: Icon(Icons.notes),
            ),
            onChanged: _notifier.setDescription,
          ),
          if (state.isEditing) ...[
            const SizedBox(height: 8),
            InputDecorator(
              decoration: const InputDecoration(
                labelText: 'Source',
                prefixIcon: Icon(Icons.input),
                enabled: false,
              ),
              child: Text(
                state.source == TransactionSource.imported
                    ? 'Imported from bank statement'
                    : 'Added manually',
              ),
            ),
          ],
          if (saveError != null) ...[
            const SizedBox(height: 16),
            Card(
              color: theme.colorScheme.errorContainer,
              child: ListTile(
                leading: Icon(Icons.error_outline, color: theme.colorScheme.onErrorContainer),
                title: Text(
                  '$saveError',
                  style: TextStyle(color: theme.colorScheme.onErrorContainer),
                ),
              ),
            ),
          ],
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: busy ? null : _save,
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            icon: busy
                ? const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.check),
            label: Text(state.isEditing ? 'Save changes' : 'Add transaction'),
          ),
        ],
      ),
    );
  }
}

class _CategoryField extends ConsumerWidget {
  const _CategoryField({
    required this.type,
    required this.categoryId,
    required this.enabled,
    required this.onChanged,
  });

  final TransactionType type;
  final int? categoryId;
  final bool enabled;
  final ValueChanged<int?> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categories = ref.watch(transactionCategoriesProvider(type));
    const decoration = InputDecoration(
      labelText: 'Category',
      prefixIcon: Icon(Icons.category_outlined),
    );
    return categories.when(
      loading: () => const InputDecorator(
        decoration: decoration,
        child: LinearProgressIndicator(),
      ),
      error: (e, _) => InputDecorator(
        decoration: decoration.copyWith(errorText: 'Could not load categories'),
        child: const SizedBox.shrink(),
      ),
      data: (list) {
        // Guard against a stale id (e.g. category of the other type / deleted).
        final selected = list.any((c) => c.id == categoryId) ? categoryId : null;
        return DropdownButtonFormField<int?>(
          // Re-create when type/selection changes so initialValue is applied.
          key: ValueKey('category-$type-$selected'),
          initialValue: selected,
          isExpanded: true,
          decoration: decoration,
          onChanged: enabled ? onChanged : null,
          items: [
            const DropdownMenuItem<int?>(value: null, child: Text('Uncategorized')),
            for (final c in list)
              DropdownMenuItem<int?>(
                value: c.id,
                child: Row(
                  children: [
                    CategoryAvatar(category: c, radius: 12),
                    const SizedBox(width: 12),
                    Flexible(child: Text(c.name, overflow: TextOverflow.ellipsis)),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}
