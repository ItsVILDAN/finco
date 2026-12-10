import 'dart:typed_data';

import 'package:finco/core/network/app_exception.dart';
import 'package:finco/data/models/enums.dart';
import 'package:finco/data/remote/dto.dart';
import 'package:finco/data/repositories/import_repository.dart';
import 'package:finco/features/import/import_notifier.dart';
import 'package:finco/features/import/statement_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockImportRepo extends Mock implements ImportRepository {}

class _MockPicker extends Mock implements StatementPicker {}

ImportRowDto _row(int i, ImportRowStatus status) => ImportRowDto(
      rowIndex: i,
      date: DateTime(2026, 11, i + 1),
      description: 'Row $i',
      amountMinor: 1000 * (i + 1),
      type: TransactionType.expense,
      status: status,
    );

final preview = ImportPreviewDto(
  previewId: 'p1',
  fileName: 'statement.xlsx',
  rows: [
    _row(0, ImportRowStatus.isNew),
    _row(1, ImportRowStatus.existing),
    _row(2, ImportRowStatus.conflict),
    _row(3, ImportRowStatus.isNew),
  ],
  summary: const ImportSummaryDto(newCount: 2, existingCount: 1, conflictCount: 1),
);

void main() {
  late _MockImportRepo repo;
  late _MockPicker picker;
  late ProviderContainer c;
  final file = PickedStatement(name: 'statement.xlsx', bytes: Uint8List.fromList([1, 2, 3]));

  setUpAll(() {
    registerFallbackValue(<int>{});
    registerFallbackValue(Uint8List(0));
  });

  setUp(() {
    repo = _MockImportRepo();
    picker = _MockPicker();
    c = ProviderContainer(overrides: [
      importRepositoryProvider.overrideWithValue(repo),
      statementPickerProvider.overrideWithValue(picker),
    ]);
    addTearDown(c.dispose);
  });

  ImportNotifier notifier() => c.read(importNotifierProvider.notifier);

  test('pick + upload -> preview with only new rows pre-selected', () async {
    when(() => picker.pick()).thenAnswer((_) async => file);
    when(() => repo.preview('statement.xlsx', any())).thenAnswer((_) async => preview);

    expect(c.read(importNotifierProvider), isA<ImportIdle>());
    await notifier().pickAndUpload();

    final state = c.read(importNotifierProvider);
    expect(state, isA<ImportPreviewReady>());
    expect((state as ImportPreviewReady).selected, {0, 3});
  });

  test('existing rows cannot be selected, conflicts can be toggled', () async {
    when(() => repo.preview(any(), any())).thenAnswer((_) async => preview);
    await notifier().upload(file);

    notifier().toggleRow(1); // existing: ignored
    notifier().toggleRow(2); // conflict: accepted
    notifier().toggleRow(0); // new: unselected
    expect((c.read(importNotifierProvider) as ImportPreviewReady).selected, {2, 3});
  });

  test('confirm sends selected rows and ends in done', () async {
    when(() => repo.preview(any(), any())).thenAnswer((_) async => preview);
    when(() => repo.confirm('p1', any())).thenAnswer((_) async => const ImportResult(
          batchId: 'b1',
          fileName: 'statement.xlsx',
          importedCount: 2,
          summary: ImportSummaryDto(newCount: 2, existingCount: 1, conflictCount: 1),
        ));
    await notifier().upload(file);

    final future = notifier().confirm();
    expect(c.read(importNotifierProvider), isA<ImportConfirming>());
    await future;

    final done = c.read(importNotifierProvider);
    expect(done, isA<ImportDone>());
    expect((done as ImportDone).result.importedCount, 2);
    final sent = verify(() => repo.confirm('p1', captureAny())).captured.single as Set<int>;
    expect(sent, {0, 3});
  });

  test('network failure while uploading -> error state with friendly message', () async {
    when(() => repo.preview(any(), any())).thenThrow(
        const AppException(AppException.unreachableMessage, kind: AppErrorKind.offline));
    await notifier().upload(file);
    final state = c.read(importNotifierProvider);
    expect(state, isA<ImportError>());
    expect((state as ImportError).message, contains("Can't reach the server"));
  });

  test('cancelled pick returns to idle; unsupported file is rejected', () async {
    when(() => picker.pick()).thenAnswer((_) async => null);
    await notifier().pickAndUpload();
    expect(c.read(importNotifierProvider), isA<ImportIdle>());

    await notifier().upload(PickedStatement(name: 'photo.jpg', bytes: Uint8List(0)));
    expect(c.read(importNotifierProvider), isA<ImportError>());
    verifyNever(() => repo.preview(any(), any()));
  });
}
