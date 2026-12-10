import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../auth/auth_notifier.dart';
import '../auth/sign_in_prompt.dart';
import 'assistant_notifier.dart';

final _dayFmt = DateFormat('dd MMM yyyy');
final _timeFmt = DateFormat('dd MMM yyyy, HH:mm');

class AssistantScreen extends ConsumerStatefulWidget {
  const AssistantScreen({super.key});

  @override
  ConsumerState<AssistantScreen> createState() => _AssistantScreenState();
}

class _AssistantScreenState extends ConsumerState<AssistantScreen> {
  final _question = TextEditingController();

  @override
  void dispose() {
    _question.dispose();
    super.dispose();
  }

  Future<void> _pickCustomRange(AssistantState state) async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 10),
      lastDate: DateUtils.dateOnly(now),
      initialDateRange: state.customRange ?? AnalysisPeriod.thisMonth.range(now),
    );
    if (picked != null) ref.read(assistantNotifierProvider.notifier).setCustomRange(picked);
  }

  void _analyze() {
    FocusScope.of(context).unfocus();
    ref.read(assistantNotifierProvider.notifier).analyze(question: _question.text);
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authStateProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('AI assistant')),
      body: SafeArea(
        child: switch (auth.status) {
          AuthStatus.unknown => const Center(child: CircularProgressIndicator()),
          AuthStatus.signedOut => const SignInPrompt(
              icon: Icons.auto_awesome,
              message: 'The AI assistant analyses your synced transactions on the Finco server. '
                  'Only aggregated totals are sent to the AI. Sign in to use it.',
            ),
          AuthStatus.signedIn => _buildContent(context),
        },
      ),
    );
  }

  Widget _buildContent(BuildContext context) {
    final theme = Theme.of(context);
    final state = ref.watch(assistantNotifierProvider);
    final notifier = ref.read(assistantNotifierProvider.notifier);
    final range = state.rangeFor(DateTime.now());

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Period', style: theme.textTheme.titleSmall),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final p in AnalysisPeriod.values)
              ChoiceChip(
                label: Text(p.label),
                selected: state.period == p,
                onSelected: state.loading
                    ? null
                    : (_) => p == AnalysisPeriod.custom
                        ? _pickCustomRange(state)
                        : notifier.selectPeriod(p),
              ),
          ],
        ),
        if (range != null) ...[
          const SizedBox(height: 8),
          Text('${_dayFmt.format(range.start)} – ${_dayFmt.format(range.end)}',
              style: theme.textTheme.bodySmall),
        ],
        const SizedBox(height: 16),
        TextField(
          key: const Key('assistant_question'),
          controller: _question,
          enabled: !state.loading,
          maxLength: 300,
          minLines: 1,
          maxLines: 3,
          textInputAction: TextInputAction.done,
          decoration: const InputDecoration(
            labelText: 'Question (optional)',
            hintText: 'e.g. Where can I cut my spending?',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 8),
        FilledButton.icon(
          key: const Key('assistant_analyze'),
          onPressed: state.loading || range == null ? null : _analyze,
          icon: state.loading
              ? const SizedBox(
                  width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.auto_awesome),
          label: Text(state.loading ? 'Analyzing…' : 'Analyze'),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Icon(Icons.info_outline, size: 16, color: theme.colorScheme.outline),
            const SizedBox(width: 6),
            Expanded(
              child: Text('AI-generated, not financial advice.',
                  style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline)),
            ),
          ],
        ),
        if (state.error != null) ...[
          const SizedBox(height: 16),
          Card(
            color: theme.colorScheme.errorContainer,
            child: ListTile(
              leading: Icon(Icons.error_outline, color: theme.colorScheme.onErrorContainer),
              title: Text(state.error!,
                  style: TextStyle(color: theme.colorScheme.onErrorContainer)),
            ),
          ),
        ],
        const SizedBox(height: 16),
        if (state.result != null)
          _ResultCard(result: state.result!, loading: state.loading, onRefresh: notifier.refresh)
        else if (!state.loading)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Text(
              'Pick a period and tap Analyze to get a summary of your spending.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium,
            ),
          ),
      ],
    );
  }
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({required this.result, required this.loading, required this.onRefresh});
  final AssistantAnalysis result;
  final bool loading;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${_dayFmt.format(result.from)} – ${_dayFmt.format(result.to)}',
                    style: theme.textTheme.titleSmall,
                  ),
                ),
                if (result.cached)
                  const Chip(
                    key: Key('assistant_cached_badge'),
                    avatar: Icon(Icons.history, size: 16),
                    label: Text('Cached'),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
            if (result.question != null) ...[
              const SizedBox(height: 4),
              Text('“${result.question}”',
                  style: theme.textTheme.bodySmall?.copyWith(fontStyle: FontStyle.italic)),
            ],
            Text('Generated ${_timeFmt.format(result.generatedAt)}',
                style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline)),
            const Divider(height: 24),
            MarkdownBody(data: result.summary, selectable: true),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                key: const Key('assistant_refresh'),
                onPressed: loading ? null : onRefresh,
                icon: const Icon(Icons.refresh),
                label: const Text('Refresh'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
