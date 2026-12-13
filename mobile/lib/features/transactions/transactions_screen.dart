import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/app_router.dart';
import '../../data/repositories/transaction_repository.dart';
import 'application/transaction_actions.dart';
import 'application/transaction_grouping.dart';
import 'application/transactions_filter_notifier.dart';
import 'widgets/status_view.dart';
import 'widgets/transaction_tile.dart';
import 'widgets/transaction_visuals.dart';
import 'widgets/transactions_filter_bar.dart';

class TransactionsScreen extends ConsumerStatefulWidget {
  const TransactionsScreen({super.key});

  @override
  ConsumerState<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends ConsumerState<TransactionsScreen> {
  late final TextEditingController _search;

  /// Rows swiped away but not yet gone from the Drift stream. Hiding them
  /// immediately keeps the dismissed Dismissible out of the tree.
  final Set<String> _pendingDeletes = {};

  @override
  void initState() {
    super.initState();
    _search = TextEditingController(text: ref.read(transactionsFilterProvider).query);
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _delete(TransactionWithCategory item) async {
    final id = item.transaction.id;
    setState(() => _pendingDeletes.add(id));
    final messenger = ScaffoldMessenger.of(context);
    final actions = ref.read(transactionActionsProvider);
    try {
      final removed = await actions.delete(id);
      if (removed == null) return;
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: const Text('Transaction deleted'),
          persist: false,
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () async {
              await actions.restore(removed);
              if (mounted) setState(() => _pendingDeletes.remove(id));
            },
          ),
        ));
    } catch (e) {
      if (mounted) setState(() => _pendingDeletes.remove(id));
      messenger.showSnackBar(SnackBar(content: Text('Could not delete: $e')));
    }
  }

  Future<bool> _confirmDelete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.delete_outline),
        title: const Text('Delete transaction?'),
        content: const Text('You can undo this right after deleting.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
        ],
      ),
    );
    return ok ?? false;
  }

  void _clearAll() {
    _search.clear();
    ref.read(transactionsFilterProvider.notifier).clear();
  }

  @override
  Widget build(BuildContext context) {
    final filter = ref.watch(transactionsFilterProvider);
    final transactions = ref.watch(filteredTransactionsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Transactions'),
        actions: [
          IconButton(
            icon: const Icon(Icons.upload_file_outlined),
            tooltip: 'Import statement',
            onPressed: () => context.push(AppRoutes.import),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        tooltip: 'Add transaction',
        onPressed: () => context.push(AppRoutes.newTransaction),
        child: const Icon(Icons.add),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
            child: _SearchField(
              controller: _search,
              onChanged: ref.read(transactionsFilterProvider.notifier).setSearchText,
              onClear: () {
                _search.clear();
                ref.read(transactionsFilterProvider.notifier).setSearchTextNow('');
              },
            ),
          ),
          TransactionsFilterBar(onClearAll: _search.clear),
          const SizedBox(height: 4),
          Expanded(
            child: transactions.when(
              skipLoadingOnReload: true,
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => StatusView(
                icon: Icons.error_outline,
                title: 'Could not load transactions',
                message: '$e',
                action: FilledButton.tonalIcon(
                  onPressed: () => ref.invalidate(filteredTransactionsProvider),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Retry'),
                ),
              ),
              data: (items) {
                final visible =
                    items.where((e) => !_pendingDeletes.contains(e.transaction.id)).toList();
                if (visible.isEmpty) {
                  return filter.isEmpty
                      ? StatusView(
                          icon: Icons.receipt_long_outlined,
                          title: 'No transactions yet',
                          message: 'Add your first income or expense, or import a bank statement.',
                          action: FilledButton.icon(
                            onPressed: () => context.push(AppRoutes.newTransaction),
                            icon: const Icon(Icons.add),
                            label: const Text('Add transaction'),
                          ),
                        )
                      : StatusView(
                          icon: Icons.search_off,
                          title: 'No results',
                          message: 'No transactions match the current search and filters.',
                          action: OutlinedButton.icon(
                            onPressed: _clearAll,
                            icon: const Icon(Icons.filter_alt_off_outlined),
                            label: const Text('Clear filters'),
                          ),
                        );
                }
                return _GroupedList(
                  groups: groupTransactionsByDay(visible),
                  confirmDelete: _confirmDelete,
                  onDelete: _delete,
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({required this.controller, required this.onChanged, required this.onClear});

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) => TextField(
        controller: controller,
        onChanged: onChanged,
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          hintText: 'Search descriptions',
          prefixIcon: const Icon(Icons.search),
          suffixIcon: ValueListenableBuilder<TextEditingValue>(
            valueListenable: controller,
            builder: (_, value, _) => value.text.isEmpty
                ? const SizedBox.shrink()
                : IconButton(
                    tooltip: 'Clear search',
                    icon: const Icon(Icons.close),
                    onPressed: onClear,
                  ),
          ),
          filled: true,
          isDense: true,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(28),
            borderSide: BorderSide.none,
          ),
        ),
      );
}

class _GroupedList extends StatelessWidget {
  const _GroupedList({required this.groups, required this.confirmDelete, required this.onDelete});

  final List<TransactionDayGroup> groups;
  final Future<bool> Function() confirmDelete;
  final void Function(TransactionWithCategory) onDelete;

  @override
  Widget build(BuildContext context) {
    // Flatten into header + row entries for a lazily built list.
    final entries = <Object>[
      for (final g in groups) ...[g, ...g.items],
    ];
    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 96),
      itemCount: entries.length,
      itemBuilder: (context, i) {
        final entry = entries[i];
        if (entry is TransactionDayGroup) return _DayHeader(group: entry);
        final item = entry as TransactionWithCategory;
        return Dismissible(
          key: ValueKey(item.transaction.id),
          direction: DismissDirection.endToStart,
          confirmDismiss: (_) => confirmDelete(),
          onDismissed: (_) => onDelete(item),
          background: const _DeleteBackground(),
          child: TransactionTile(
            item: item,
            onTap: () => context.push(
              AppRoutes.editTransaction(item.transaction.id),
              extra: item.category,
            ),
          ),
        );
      },
    );
  }
}

class _DayHeader extends StatelessWidget {
  const _DayHeader({required this.group});

  final TransactionDayGroup group;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final net = group.netMinor;
    final style = theme.textTheme.labelLarge?.copyWith(color: theme.colorScheme.primary);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Row(
        children: [
          Expanded(child: Text(formatDayHeader(group.day), style: style)),
          if (net != null)
            Text(
              formatSignedMoney(net, group.currency),
              style: theme.textTheme.labelMedium
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
        ],
      ),
    );
  }
}

class _DeleteBackground extends StatelessWidget {
  const _DeleteBackground();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      color: scheme.errorContainer,
      alignment: Alignment.centerRight,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('Delete', style: TextStyle(color: scheme.onErrorContainer)),
          const SizedBox(width: 8),
          Icon(Icons.delete_outline, color: scheme.onErrorContainer),
        ],
      ),
    );
  }
}
