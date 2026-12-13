import 'package:finco/data/local/app_database.dart';
import 'package:finco/data/remote/dto.dart';
import 'package:finco/features/auth/auth_notifier.dart';
import 'package:finco/features/import/import_notifier.dart';
import 'package:finco/features/import/import_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAuth extends AuthNotifier {
  _FakeAuth(this.initial);
  final AuthState initial;

  @override
  AuthState build() => initial;
}

class _FakeImport extends ImportNotifier {
  _FakeImport(this.initial);
  final ImportState initial;

  @override
  ImportState build() => initial;
}

ImportRowDto _row(int i, String desc, ImportRowStatus status) => ImportRowDto(
      rowIndex: i,
      date: DateTime(2026, 11, i + 1),
      description: desc,
      amountMinor: 50000,
      type: TransactionType.expense,
      status: status,
    );

Widget _app(
  AuthState auth,
  ImportState import, {
  List<ImportBatchEntry> history = const [],
  List<BankDto> banks = const [],
}) =>
    ProviderScope(
      overrides: [
        authStateProvider.overrideWith(() => _FakeAuth(auth)),
        importNotifierProvider.overrideWith(() => _FakeImport(import)),
        importHistoryProvider.overrideWith((ref) => Stream.value(history)),
        supportedBanksProvider.overrideWith((ref) async => banks),
      ],
      child: const MaterialApp(home: ImportScreen()),
    );

void main() {
  testWidgets('signed out: explains and offers sign in', (tester) async {
    await tester.pumpWidget(_app(const AuthState.signedOut(), const ImportIdle()));
    await tester.pump();

    expect(find.text('Sign in required'), findsOneWidget);
    expect(find.byKey(const Key('sign_in_prompt_button')), findsOneWidget);
    expect(find.byKey(const Key('import_pick_file')), findsNothing);
  });

  testWidgets('signed in, idle: shows file button and import history', (tester) async {
    await tester.pumpWidget(_app(
      const AuthState.signedIn(AuthUser(id: '1', email: 'me@finco.app')),
      const ImportIdle(),
      history: [
        ImportBatchEntry(
          id: 'b1',
          fileName: 'november.xlsx',
          importedAt: DateTime(2026, 12, 1, 9, 30),
          newCount: 12,
          existingCount: 3,
          conflictCount: 1,
        ),
      ],
    ));
    await tester.pump();

    expect(find.byKey(const Key('import_pick_file')), findsOneWidget);
    expect(find.text('Import history'), findsOneWidget);
    expect(find.text('november.xlsx'), findsOneWidget);
  });

  testWidgets('preview lists rows with statuses and selection', (tester) async {
    final preview = ImportPreviewDto(
      previewId: 'p1',
      fileName: 'statement.xlsx',
      rows: [
        _row(0, 'Globus', ImportRowStatus.isNew),
        _row(1, 'Netflix', ImportRowStatus.existing),
        _row(2, 'Taxi', ImportRowStatus.conflict),
      ],
      summary: const ImportSummaryDto(newCount: 1, existingCount: 1, conflictCount: 1),
    );
    await tester.pumpWidget(_app(
      const AuthState.signedIn(AuthUser(id: '1', email: 'me@finco.app')),
      ImportPreviewReady(preview, const {0}),
    ));
    await tester.pump();

    expect(find.text('Globus'), findsOneWidget);
    expect(find.text('New'), findsOneWidget);
    expect(find.text('Already imported'), findsOneWidget);
    expect(find.text('Possible duplicate'), findsOneWidget);
    expect(find.text('Import 1'), findsOneWidget);

    Checkbox box(int i) => tester.widget<Checkbox>(
        find.descendant(of: find.byKey(Key('import_row_$i')), matching: find.byType(Checkbox)));
    expect(box(0).value, isTrue);
    expect(box(1).value, isFalse);
    expect(box(1).onChanged, isNull, reason: 'existing rows are disabled');
    expect(box(2).value, isFalse);
    expect(box(2).onChanged, isNotNull, reason: 'conflicts can be accepted');

    // Toggling a conflict row selects it (real notifier logic).
    await tester.tap(find.byKey(const Key('import_row_2')));
    await tester.pump();
    expect(box(2).value, isTrue);
    expect(find.text('Import 2'), findsOneWidget);
  });

  testWidgets('supported banks: error state offers retry', (tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [
        authStateProvider.overrideWith(
          () => _FakeAuth(const AuthState.signedIn(AuthUser(id: '1', email: 'me@finco.app'))),
        ),
        importNotifierProvider.overrideWith(() => _FakeImport(const ImportIdle())),
        importHistoryProvider.overrideWith((ref) => Stream.value(const [])),
        supportedBanksProvider.overrideWith((ref) async => throw Exception('offline')),
      ],
      child: const MaterialApp(home: ImportScreen()),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Supported banks'), findsOneWidget);
    expect(find.text('Could not load supported banks'), findsOneWidget);
    expect(find.byKey(const Key('banks_retry')), findsOneWidget);
  });

  testWidgets('supported banks: empty list shows an empty state', (tester) async {
    await tester.pumpWidget(_app(
      const AuthState.signedIn(AuthUser(id: '1', email: 'me@finco.app')),
      const ImportIdle(),
    ));
    await tester.pumpAndSettle();

    expect(find.text('No banks available'), findsOneWidget);
  });
}
