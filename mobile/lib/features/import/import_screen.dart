import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/utils/money.dart';
import '../../core/theme/app_theme.dart';
import '../../data/local/app_database.dart';
import '../../data/remote/dto.dart';
import '../auth/auth_notifier.dart';
import '../auth/sign_in_prompt.dart';
import 'import_notifier.dart';
import 'widgets/supported_banks.dart';

final _dateFmt = DateFormat('dd MMM yyyy');
final _dateTimeFmt = DateFormat('dd MMM yyyy, HH:mm');

class ImportScreen extends ConsumerWidget {
  const ImportScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authStateProvider);
    final state = ref.watch(importNotifierProvider);

    final Widget body;
    Widget? bottom;
    if (auth.status == AuthStatus.unknown) {
      body = const Center(child: CircularProgressIndicator());
    } else if (!auth.isSignedIn) {
      body = const SignInPrompt(
        icon: Icons.upload_file,
        message:
            'Statement import runs on the Finco server, which parses the file and '
            'checks for duplicates. Sign in to import your bank statements.',
      );
    } else {
      switch (state) {
        case ImportIdle() || ImportPicking() || ImportUploading():
          body = _StartView(state: state);
        case ImportPreviewReady(:final preview, :final selected):
          body = _PreviewView(
            preview: preview,
            selected: selected,
            enabled: true,
          );
          bottom = _PreviewActions(selectedCount: selected.length, busy: false);
        case ImportConfirming(:final preview, :final selected):
          body = _PreviewView(
            preview: preview,
            selected: selected,
            enabled: false,
          );
          bottom = _PreviewActions(selectedCount: selected.length, busy: true);
        case ImportDone(:final result):
          body = _DoneView(
            fileName: result.fileName,
            imported: result.importedCount,
            summary: result.summary,
          );
        case ImportError():
          body = _ErrorView(error: state);
      }
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Import statement')),
      body: SafeArea(child: body),
      bottomNavigationBar: bottom,
    );
  }
}

// ---------------------------------------------------------------------------

class _StartView extends ConsumerWidget {
  const _StartView({required this.state});
  final ImportState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final busy = state is! ImportIdle;
    final history = ref.watch(importHistoryProvider);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.account_balance,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'MBank statement',
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Choose an exported statement (.xls, .xlsx or .pdf). You will see a preview '
                  'before anything is saved. Transactions already imported are detected and '
                  'never duplicated.',
                  style: theme.textTheme.bodyMedium,
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    key: const Key('import_pick_file'),
                    onPressed: busy
                        ? null
                        : () => ref
                              .read(importNotifierProvider.notifier)
                              .pickAndUpload(),
                    icon: busy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.upload_file),
                    label: Text(switch (state) {
                      ImportPicking() => 'Choosing file…',
                      ImportUploading(:final fileName) => 'Reading $fileName…',
                      _ => 'Choose file',
                    }),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 24),
        const SupportedBanksSection(),
        const SizedBox(height: 24),
        Text('Import history', style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        ...history.when(
          data: (batches) => batches.isEmpty
              ? [
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Text(
                      'No imports yet',
                      style: theme.textTheme.bodyMedium,
                    ),
                  ),
                ]
              : [for (final b in batches) _BatchTile(batch: b)],
          loading: () => [const Center(child: CircularProgressIndicator())],
          error: (e, _) => [Text('Could not load history: $e')],
        ),
      ],
    );
  }
}

class _BatchTile extends StatelessWidget {
  const _BatchTile({required this.batch});
  final ImportBatchEntry batch;

  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      leading: const Icon(Icons.description_outlined),
      title: Text(batch.fileName, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        '${_dateTimeFmt.format(batch.importedAt)}\n'
        '${batch.newCount} new · ${batch.existingCount} already imported · '
        '${batch.conflictCount} possible duplicates',
      ),
      isThreeLine: true,
    ),
  );
}

// ---------------------------------------------------------------------------

class _PreviewView extends ConsumerWidget {
  const _PreviewView({
    required this.preview,
    required this.selected,
    required this.enabled,
  });
  final ImportPreviewDto preview;
  final Set<int> selected;
  final bool enabled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final s = preview.summary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(preview.fileName, style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _CountChip(status: ImportRowStatus.isNew, count: s.newCount),
                  _CountChip(
                    status: ImportRowStatus.existing,
                    count: s.existingCount,
                  ),
                  _CountChip(
                    status: ImportRowStatus.conflict,
                    count: s.conflictCount,
                  ),
                ],
              ),
              if (s.conflictCount > 0) ...[
                const SizedBox(height: 8),
                Text(
                  'Possible duplicates have the same date and amount as an existing '
                  'transaction. Tick them only if they are really separate payments.',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: preview.rows.isEmpty
              ? const Center(child: Text('No transactions found in this file'))
              : ListView.builder(
                  key: const Key('import_preview_list'),
                  itemCount: preview.rows.length,
                  itemBuilder: (context, i) {
                    final row = preview.rows[i];
                    return _RowTile(
                      row: row,
                      selected: selected.contains(row.rowIndex),
                      onToggle:
                          enabled && row.status != ImportRowStatus.existing
                          ? () => ref
                                .read(importNotifierProvider.notifier)
                                .toggleRow(row.rowIndex)
                          : null,
                    );
                  },
                ),
        ),
      ],
    );
  }
}

/// Status label + tinted chip colours (text is always shown, so meaning
/// never relies on colour alone).
({String label, IconData icon, Color bg, Color fg}) _statusStyle(
  BuildContext context,
  ImportRowStatus s,
) {
  final t = FincoColors.of(context);
  return switch (s) {
    ImportRowStatus.isNew => (
      label: 'New',
      icon: Icons.fiber_new_outlined,
      bg: t.successBg,
      fg: t.successFg,
    ),
    ImportRowStatus.existing => (
      label: 'Already imported',
      icon: Icons.check_circle_outline,
      bg: t.neutralBg,
      fg: t.neutralFg,
    ),
    ImportRowStatus.conflict => (
      label: 'Possible duplicate',
      icon: Icons.warning_amber_rounded,
      bg: t.warningBg,
      fg: t.warningFg,
    ),
  };
}

class _CountChip extends StatelessWidget {
  const _CountChip({required this.status, required this.count});
  final ImportRowStatus status;
  final int count;

  @override
  Widget build(BuildContext context) {
    final style = _statusStyle(context, status);
    return Chip(
      avatar: Icon(style.icon, size: 18, color: style.fg),
      label: Text('$count ${style.label.toLowerCase()}'),
      labelStyle: TextStyle(color: style.fg, fontWeight: FontWeight.w600),
      backgroundColor: style.bg,
      side: BorderSide.none,
      visualDensity: VisualDensity.compact,
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});
  final ImportRowStatus status;

  @override
  Widget build(BuildContext context) {
    final style = _statusStyle(context, status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: style.bg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        style.label,
        style: TextStyle(
          color: style.fg,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _RowTile extends StatelessWidget {
  const _RowTile({
    required this.row,
    required this.selected,
    required this.onToggle,
  });
  final ImportRowDto row;
  final bool selected;
  final VoidCallback? onToggle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isExpense = row.type == TransactionType.expense;
    final amount =
        '${isExpense ? '−' : '+'}${formatMoney(row.amountMinor, row.currency)}';
    final dimmed = row.status == ImportRowStatus.existing;
    return Opacity(
      opacity: dimmed ? 0.6 : 1,
      child: ListTile(
        key: Key('import_row_${row.rowIndex}'),
        onTap: onToggle,
        leading: Checkbox(
          value: selected,
          onChanged: onToggle == null ? null : (_) => onToggle!(),
        ),
        title: Text(
          row.description.isEmpty ? '(no description)' : row.description,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text([
                if (row.categoryName != null) row.categoryName!,
                _dateFmt.format(row.date),
              ].join(' · ')),
              _StatusChip(status: row.status),
            ],
          ),
        ),
        trailing: Text(
          amount,
          style: theme.textTheme.titleSmall?.copyWith(
            color: isExpense ? FincoColors.of(context).expense : FincoColors.of(context).income,
            fontFeatures: AppTheme.tabular,
          ),
        ),
      ),
    );
  }
}

class _PreviewActions extends ConsumerWidget {
  const _PreviewActions({required this.selectedCount, required this.busy});
  final int selectedCount;
  final bool busy;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(importNotifierProvider.notifier);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton(
                key: const Key('import_cancel'),
                onPressed: busy ? null : notifier.reset,
                child: const Text('Cancel'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: FilledButton(
                key: const Key('import_confirm'),
                onPressed: busy || selectedCount == 0 ? null : notifier.confirm,
                child: busy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text('Import $selectedCount'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------

class _DoneView extends ConsumerWidget {
  const _DoneView({
    required this.fileName,
    required this.imported,
    required this.summary,
  });
  final String fileName;
  final int imported;
  final ImportSummaryDto summary;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.check_circle,
              size: 72,
              color: theme.colorScheme.primary,
            ),
            const SizedBox(height: 16),
            Text('Import complete', style: theme.textTheme.headlineSmall),
            const SizedBox(height: 8),
            Text(fileName, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            Text(
              '$imported transactions imported',
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Text('${summary.existingCount} already imported were skipped'),
            if (summary.conflictCount > 0)
              Text(
                '${summary.conflictCount} possible duplicates were reviewed',
              ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: () {
                ref.read(importNotifierProvider.notifier).reset();
                if (context.canPop()) context.pop();
              },
              child: const Text('Done'),
            ),
            TextButton(
              onPressed: () =>
                  ref.read(importNotifierProvider.notifier).reset(),
              child: const Text('Import another file'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorView extends ConsumerWidget {
  const _ErrorView({required this.error});
  final ImportError error;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final notifier = ref.read(importNotifierProvider.notifier);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline, size: 64, color: theme.colorScheme.error),
            const SizedBox(height: 16),
            Text(
              error.message,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge,
            ),
            const SizedBox(height: 24),
            if (error.preview != null)
              FilledButton(
                onPressed: notifier.backToPreview,
                child: const Text('Back to preview'),
              )
            else
              FilledButton(
                onPressed: notifier.pickAndUpload,
                child: const Text('Choose another file'),
              ),
            TextButton(
              onPressed: notifier.reset,
              child: const Text('Start over'),
            ),
          ],
        ),
      ),
    );
  }
}
