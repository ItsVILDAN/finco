import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/local/app_database.dart';
import '../../../data/repositories/transaction_repository.dart';
import '../application/transactions_filter_notifier.dart';
import 'transaction_visuals.dart';

/// Horizontally scrolling chips: type, category, date range, clear.
class TransactionsFilterBar extends ConsumerWidget {
  const TransactionsFilterBar({super.key, required this.onClearAll});

  /// Called after "Clear" so the screen can also reset its search field.
  final VoidCallback onClearAll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(transactionsFilterProvider);
    final notifier = ref.read(transactionsFilterProvider.notifier);
    final categoryId = filter.categoryId;
    final selectedCategory = categoryId == null
        ? null
        : ref
            .watch(transactionCategoriesProvider(null))
            .value
            ?.where((c) => c.id == categoryId)
            .firstOrNull;

    final hasRange = filter.from != null || filter.to != null;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Row(
        spacing: 8,
        children: [
          for (final (label, type) in const [
            ('All', null),
            ('Income', TransactionType.income),
            ('Expense', TransactionType.expense),
          ])
            ChoiceChip(
              label: Text(label),
              selected: filter.type == type,
              onSelected: (_) => notifier.setType(type),
            ),
          FilterChip(
            avatar: selectedCategory == null
                ? const Icon(Icons.category_outlined, size: 18)
                : Icon(categoryIcon(selectedCategory.iconCodePoint), size: 18),
            label: Text(selectedCategory?.name ?? 'Category'),
            selected: categoryId != null,
            showCheckmark: false,
            onSelected: (_) => _pickCategory(context, filter, notifier),
            onDeleted: categoryId == null ? null : () => notifier.setCategory(null),
          ),
          FilterChip(
            avatar: const Icon(Icons.date_range_outlined, size: 18),
            label: Text(hasRange ? _rangeLabel(filter) : 'Date'),
            selected: hasRange,
            showCheckmark: false,
            onSelected: (_) => _pickDateRange(context, filter, notifier),
            onDeleted: hasRange ? () => notifier.setDateRange(null, null) : null,
          ),
          if (!filter.isEmpty)
            ActionChip(
              avatar: const Icon(Icons.filter_alt_off_outlined, size: 18),
              label: const Text('Clear'),
              onPressed: () {
                notifier.clear();
                onClearAll();
              },
            ),
        ],
      ),
    );
  }

  static String _rangeLabel(TransactionFilter f) {
    final from = f.from;
    // `to` is exclusive; show the last included day.
    final to = f.to?.subtract(const Duration(days: 1));
    if (from != null && to != null) {
      return from == to ? formatShortDate(from) : '${formatShortDate(from)} – ${formatShortDate(to)}';
    }
    if (from != null) return 'From ${formatShortDate(from)}';
    return 'Until ${formatShortDate(to!)}';
  }

  Future<void> _pickDateRange(
    BuildContext context,
    TransactionFilter filter,
    TransactionsFilterNotifier notifier,
  ) async {
    final now = DateTime.now();
    final from = filter.from;
    final to = filter.to?.subtract(const Duration(days: 1));
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year + 1, 12, 31),
      initialDateRange: from != null && to != null ? DateTimeRange(start: from, end: to) : null,
      helpText: 'Filter by date',
    );
    if (picked != null) notifier.setDateRange(picked.start, picked.end);
  }

  Future<void> _pickCategory(
    BuildContext context,
    TransactionFilter filter,
    TransactionsFilterNotifier notifier,
  ) async {
    // Record wrapper distinguishes "All categories" (null id) from dismissing the sheet.
    final result = await showModalBottomSheet<(int?,)>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => _CategorySheet(type: filter.type, selectedId: filter.categoryId),
    );
    if (result != null) notifier.setCategory(result.$1);
  }
}

class _CategorySheet extends ConsumerWidget {
  const _CategorySheet({required this.type, required this.selectedId});

  final TransactionType? type;
  final int? selectedId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categories = ref.watch(transactionCategoriesProvider(type));
    final check = Icon(Icons.check, color: Theme.of(context).colorScheme.primary);

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.7),
      child: categories.when(
        loading: () => const Padding(
          padding: EdgeInsets.all(32),
          child: Center(child: CircularProgressIndicator()),
        ),
        error: (e, _) => Padding(
          padding: const EdgeInsets.all(32),
          child: Text('Could not load categories: $e'),
        ),
        data: (list) => ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.only(bottom: 16),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: Text('Filter by category', style: Theme.of(context).textTheme.titleMedium),
            ),
            ListTile(
              leading: const CircleAvatar(child: Icon(Icons.all_inclusive)),
              title: const Text('All categories'),
              trailing: selectedId == null ? check : null,
              onTap: () => Navigator.of(context).pop((null,)),
            ),
            for (final c in list)
              ListTile(
                leading: CategoryAvatar(category: c),
                title: Text(c.name),
                subtitle: type == null
                    ? Text(c.type == TransactionType.income ? 'Income' : 'Expense')
                    : null,
                trailing: selectedId == c.id ? check : null,
                onTap: () => Navigator.of(context).pop((c.id,)),
              ),
          ],
        ),
      ),
    );
  }
}
