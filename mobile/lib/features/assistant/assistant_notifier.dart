import 'package:flutter/material.dart' show DateTimeRange, DateUtils;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/app_exception.dart';
import '../../core/network/sync_notifier.dart';
import '../../data/repositories/assistant_repository.dart';

export '../../data/repositories/assistant_repository.dart' show AssistantAnalysis;

enum AnalysisPeriod {
  thisMonth('This month'),
  last3Months('Last 3 months'),
  last6Months('Last 6 months'),
  custom('Custom');

  const AnalysisPeriod(this.label);
  final String label;

  /// Inclusive date range for the preset (calendar months, ending today).
  DateTimeRange? range(DateTime today) {
    final end = DateUtils.dateOnly(today);
    return switch (this) {
      thisMonth => DateTimeRange(start: DateTime(end.year, end.month), end: end),
      last3Months => DateTimeRange(start: DateTime(end.year, end.month - 2), end: end),
      last6Months => DateTimeRange(start: DateTime(end.year, end.month - 5), end: end),
      custom => null,
    };
  }
}

class AssistantState {
  const AssistantState({
    this.period = AnalysisPeriod.thisMonth,
    this.customRange,
    this.loading = false,
    this.result,
    this.error,
  });

  final AnalysisPeriod period;
  final DateTimeRange? customRange;
  final bool loading;

  /// Last result (restored from local cache on start).
  final AssistantAnalysis? result;
  final String? error;

  DateTimeRange? rangeFor(DateTime today) =>
      period == AnalysisPeriod.custom ? customRange : period.range(today);

  AssistantState copyWith({
    AnalysisPeriod? period,
    DateTimeRange? Function()? customRange,
    bool? loading,
    AssistantAnalysis? Function()? result,
    String? Function()? error,
  }) =>
      AssistantState(
        period: period ?? this.period,
        customRange: customRange != null ? customRange() : this.customRange,
        loading: loading ?? this.loading,
        result: result != null ? result() : this.result,
        error: error != null ? error() : this.error,
      );
}

/// Only calls the backend from [analyze] (an explicit user action).
class AssistantNotifier extends Notifier<AssistantState> {
  AssistantNotifier({DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;

  @override
  AssistantState build() {
    AssistantAnalysis? cached;
    try {
      cached = ref.read(assistantRepositoryProvider).lastResult();
    } catch (_) {
      cached = null;
    }
    return AssistantState(result: cached);
  }

  void selectPeriod(AnalysisPeriod period) =>
      state = state.copyWith(period: period, error: () => null);

  void setCustomRange(DateTimeRange range) => state = state.copyWith(
        period: AnalysisPeriod.custom,
        customRange: () => range,
        error: () => null,
      );

  Future<void> analyze({String? question, bool forceRefresh = false}) async {
    if (state.loading) return;
    final range = state.rangeFor(_clock());
    if (range == null) {
      state = state.copyWith(error: () => 'Choose a date range first');
      return;
    }
    state = state.copyWith(loading: true, error: () => null);
    // Make sure the server sees the latest local transactions (best effort).
    await ref.read(syncNotifierProvider.notifier).syncNow();
    try {
      final result = await ref.read(assistantRepositoryProvider).analyze(
            from: range.start,
            to: range.end,
            question: question,
            forceRefresh: forceRefresh,
          );
      if (ref.mounted) state = state.copyWith(loading: false, result: () => result);
    } catch (e) {
      if (ref.mounted) {
        state = state.copyWith(loading: false, error: () => AppException.from(e).message);
      }
    }
  }

  /// Re-runs the last analysis bypassing the server cache.
  Future<void> refresh() async {
    final last = state.result;
    if (last == null) return analyze(forceRefresh: true);
    state = state.copyWith(
      period: AnalysisPeriod.custom,
      customRange: () => DateTimeRange(start: last.from, end: last.to),
    );
    return analyze(question: last.question, forceRefresh: true);
  }
}

final assistantNotifierProvider =
    NotifierProvider<AssistantNotifier, AssistantState>(AssistantNotifier.new);
