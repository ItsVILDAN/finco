import 'package:finco/core/network/app_exception.dart';
import 'package:finco/data/repositories/assistant_repository.dart';
import 'package:finco/data/repositories/sync_repository.dart';
import 'package:finco/features/assistant/assistant_notifier.dart';
import 'package:finco/features/assistant/assistant_screen.dart';
import 'package:finco/features/auth/auth_notifier.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockAssistantRepo extends Mock implements AssistantRepository {}

class _MockSyncRepo extends Mock implements SyncRepository {}

class _FakeAuth extends AuthNotifier {
  _FakeAuth(this.initial);
  final AuthState initial;

  @override
  AuthState build() => initial;
}

const _signedIn = AuthState.signedIn(AuthUser(id: '1', email: 'me@finco.app'));

final _cached = AssistantAnalysis(
  from: DateTime(2026, 11, 1),
  to: DateTime(2026, 11, 30),
  summary: '## November\n- Food is your **largest** category',
  cached: true,
  generatedAt: DateTime(2026, 12, 1, 8, 15),
);

void main() {
  late _MockAssistantRepo repo;
  late _MockSyncRepo sync;

  setUpAll(() => registerFallbackValue(DateTime(2000)));

  setUp(() {
    repo = _MockAssistantRepo();
    sync = _MockSyncRepo();
    when(() => sync.syncNow()).thenAnswer((_) async => const SyncReport(pushed: 0, pulled: 0));
  });

  List<Override> overrides(AuthState auth) => [
        authStateProvider.overrideWith(() => _FakeAuth(auth)),
        assistantRepositoryProvider.overrideWithValue(repo),
        syncRepositoryProvider.overrideWithValue(sync),
      ];

  testWidgets('signed out shows sign-in prompt', (tester) async {
    when(() => repo.lastResult()).thenReturn(null);
    await tester.pumpWidget(ProviderScope(
      overrides: overrides(const AuthState.signedOut()),
      child: const MaterialApp(home: AssistantScreen()),
    ));
    expect(find.text('Sign in required'), findsOneWidget);
    expect(find.byKey(const Key('assistant_analyze')), findsNothing);
  });

  testWidgets('shows the cached result on open without calling the server', (tester) async {
    when(() => repo.lastResult()).thenReturn(_cached);
    await tester.pumpWidget(ProviderScope(
      overrides: overrides(_signedIn),
      child: const MaterialApp(home: AssistantScreen()),
    ));
    await tester.pump();

    expect(find.byKey(const Key('assistant_cached_badge')), findsOneWidget);
    expect(find.textContaining('largest', findRichText: true), findsOneWidget);
    expect(find.text('AI-generated, not financial advice.'), findsOneWidget);
    verifyNever(() => repo.analyze(
        from: any(named: 'from'),
        to: any(named: 'to'),
        question: any(named: 'question'),
        forceRefresh: any(named: 'forceRefresh')));
  });

  group('AssistantNotifier', () {
    ProviderContainer container() {
      final c = ProviderContainer(overrides: [
        ...overrides(_signedIn),
        assistantNotifierProvider
            .overrideWith(() => AssistantNotifier(clock: () => DateTime(2026, 12, 10))),
      ]);
      addTearDown(c.dispose);
      return c;
    }

    test('analyze syncs first, then requests the selected period', () async {
      when(() => repo.lastResult()).thenReturn(null);
      when(() => repo.analyze(
            from: any(named: 'from'),
            to: any(named: 'to'),
            question: any(named: 'question'),
            forceRefresh: any(named: 'forceRefresh'),
          )).thenAnswer((_) async => _cached);
      final c = container();
      c.read(assistantNotifierProvider.notifier).selectPeriod(AnalysisPeriod.last3Months);

      await c.read(assistantNotifierProvider.notifier).analyze(question: 'Tips?');

      verify(() => sync.syncNow()).called(1);
      verify(() => repo.analyze(
            from: DateTime(2026, 10, 1),
            to: DateTime(2026, 12, 10),
            question: 'Tips?',
            forceRefresh: false,
          )).called(1);
      expect(c.read(assistantNotifierProvider).result, same(_cached));
    });

    test('503 surfaces the not-configured message', () async {
      when(() => repo.lastResult()).thenReturn(null);
      when(() => repo.analyze(
            from: any(named: 'from'),
            to: any(named: 'to'),
            question: any(named: 'question'),
            forceRefresh: any(named: 'forceRefresh'),
          )).thenThrow(const AppException('AI assistant is not configured on the server',
          statusCode: 503));
      final c = container();
      await c.read(assistantNotifierProvider.notifier).analyze();
      final state = c.read(assistantNotifierProvider);
      expect(state.loading, isFalse);
      expect(state.error, 'AI assistant is not configured on the server');
    });
  });
}
