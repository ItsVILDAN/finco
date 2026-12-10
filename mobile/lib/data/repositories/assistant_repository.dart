import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/di/providers.dart';
import '../../core/network/app_exception.dart';
import '../../core/network/network_providers.dart';
import '../remote/finco_api.dart';

class AssistantAnalysis {
  const AssistantAnalysis({
    required this.from,
    required this.to,
    this.question,
    required this.summary,
    required this.cached,
    required this.generatedAt,
  });

  final DateTime from;
  final DateTime to;
  final String? question;

  /// Markdown text.
  final String summary;

  /// True when the server returned a cached answer.
  final bool cached;
  final DateTime generatedAt;

  Map<String, dynamic> toJson() => {
        'from': _day.format(from),
        'to': _day.format(to),
        'question': question,
        'summary': summary,
        'cached': cached,
        'generated_at': generatedAt.toUtc().toIso8601String(),
      };

  factory AssistantAnalysis.fromJson(Map<String, dynamic> json) => AssistantAnalysis(
        from: DateTime.parse(json['from'] as String),
        to: DateTime.parse(json['to'] as String),
        question: json['question'] as String?,
        summary: json['summary'] as String,
        cached: json['cached'] as bool? ?? false,
        generatedAt: parseInstant(json['generated_at'] as String),
      );
}

final _day = DateFormat('yyyy-MM-dd');

class AssistantRepository {
  AssistantRepository(this._api, this._prefs);

  final FincoApi _api;
  final SharedPreferences _prefs;

  static const cacheKey = 'assistant.last_result';

  /// Throws [AppException]; a 503 means Gemini isn't configured server-side.
  Future<AssistantAnalysis> analyze({
    required DateTime from,
    required DateTime to,
    String? question,
    bool forceRefresh = false,
  }) async {
    final q = question?.trim();
    try {
      final res = await _api.analyze(AnalyzeRequestDto(
        from: _day.format(from),
        to: _day.format(to),
        question: (q == null || q.isEmpty) ? null : q,
        forceRefresh: forceRefresh,
      ));
      final analysis = AssistantAnalysis(
        from: from,
        to: to,
        question: (q == null || q.isEmpty) ? null : q,
        summary: res.summary,
        cached: res.cached,
        generatedAt: parseInstant(res.generatedAt),
      );
      await _prefs.setString(cacheKey, jsonEncode(analysis.toJson()));
      return analysis;
    } catch (e) {
      final ex = AppException.from(e);
      if (ex.statusCode == 503) {
        throw const AppException('AI assistant is not configured on the server',
            kind: AppErrorKind.server, statusCode: 503);
      }
      throw ex;
    }
  }

  /// The last analysis shown, persisted so it appears again without a request.
  AssistantAnalysis? lastResult() {
    final raw = _prefs.getString(cacheKey);
    if (raw == null) return null;
    try {
      return AssistantAnalysis.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<void> clearCache() => _prefs.remove(cacheKey);
}

final assistantRepositoryProvider = Provider<AssistantRepository>((ref) => AssistantRepository(
      ref.watch(fincoApiProvider),
      ref.watch(sharedPreferencesProvider),
    ));
