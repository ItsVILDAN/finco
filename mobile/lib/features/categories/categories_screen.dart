import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/local/app_database.dart';
import '../transactions/application/transactions_filter_notifier.dart';
import '../transactions/widgets/status_view.dart';
import '../transactions/widgets/transaction_visuals.dart';

/// All categories in a lazy grid, live from Drift.
class CategoriesScreen extends ConsumerWidget {
  const CategoriesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categories = ref.watch(transactionCategoriesProvider(null));

    return Scaffold(
      appBar: AppBar(title: const Text('Categories')),
      body: categories.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => StatusView(
          icon: Icons.error_outline,
          title: 'Could not load categories',
          message: '$e',
          action: FilledButton.tonalIcon(
            onPressed: () => ref.invalidate(transactionCategoriesProvider(null)),
            icon: const Icon(Icons.refresh),
            label: const Text('Retry'),
          ),
        ),
        data: (list) => list.isEmpty
            ? const StatusView(icon: Icons.category_outlined, title: 'No categories yet')
            : GridView.builder(
                padding: const EdgeInsets.all(16),
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 180,
                  mainAxisExtent: 128,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                ),
                itemCount: list.length,
                itemBuilder: (context, i) => _CategoryCard(category: list[i]),
              ),
      ),
    );
  }
}

class _CategoryCard extends StatelessWidget {
  const _CategoryCard({required this.category});
  final CategoryEntry category;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = category;
    final note = c.excludeFromStats ? 'Not counted in stats' : c.type.label;
    return Semantics(
      label: '${c.name}, $note',
      excludeSemantics: true,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CategoryAvatar(category: c),
              const Spacer(),
              Text(
                c.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleSmall,
              ),
              const SizedBox(height: 2),
              Text(
                note,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: c.excludeFromStats
                      ? theme.colorScheme.tertiary
                      : amountColor(context, c.type),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
