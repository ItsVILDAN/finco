import 'package:flutter/material.dart';

import '../../../data/local/app_database.dart';
import '../../../data/repositories/transaction_repository.dart';
import '../application/transaction_grouping.dart';
import 'transaction_visuals.dart';
import '../../../core/utils/money.dart';

/// One transaction row: category avatar, description, category/source, signed amount.
class TransactionTile extends StatelessWidget {
  const TransactionTile({super.key, required this.item, this.onTap});

  final TransactionWithCategory item;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final t = item.transaction;
    final categoryName = item.category?.name ?? 'Uncategorized';
    final title = t.description.trim().isEmpty ? categoryName : t.description.trim();
    final imported = t.source == TransactionSource.imported;

    return ListTile(
      onTap: onTap,
      leading: Hero(
        tag: transactionHeroTag(t.id),
        child: CategoryAvatar(category: item.category),
      ),
      title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Row(
        children: [
          Flexible(child: Text(categoryName, maxLines: 1, overflow: TextOverflow.ellipsis)),
          if (imported) ...[
            const SizedBox(width: 6),
            Icon(Icons.file_download_outlined, size: 14, color: theme.colorScheme.outline),
            Text(
              ' Imported',
              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline),
            ),
          ],
        ],
      ),
      trailing: Text(
        formatSignedMoney(signedAmountMinor(t), t.currency),
        semanticsLabel: '${t.type.label} ${formatMoney(t.amountMinor, t.currency)}',
        style: theme.textTheme.titleSmall?.copyWith(
          color: amountColor(context, t.type),
          fontWeight: FontWeight.w600,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}
