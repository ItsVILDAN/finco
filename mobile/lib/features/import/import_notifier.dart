import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/app_exception.dart';
import '../../data/local/app_database.dart';
import '../../data/remote/dto.dart';
import '../../data/repositories/import_repository.dart';
import 'statement_picker.dart';

sealed class ImportState {
  const ImportState();
}

class ImportIdle extends ImportState {
  const ImportIdle();
}

class ImportPicking extends ImportState {
  const ImportPicking();
}

class ImportUploading extends ImportState {
  const ImportUploading(this.fileName);
  final String fileName;
}

/// Preview loaded; [selected] holds accepted `row_index`es.
class ImportPreviewReady extends ImportState {
  const ImportPreviewReady(this.preview, this.selected);
  final ImportPreviewDto preview;
  final Set<int> selected;
}

class ImportConfirming extends ImportState {
  const ImportConfirming(this.preview, this.selected);
  final ImportPreviewDto preview;
  final Set<int> selected;
}

class ImportDone extends ImportState {
  const ImportDone(this.result);
  final ImportResult result;
}

class ImportError extends ImportState {
  const ImportError(this.message, {this.preview, this.selected = const {}});
  final String message;

  /// When confirming failed, the preview to go back to.
  final ImportPreviewDto? preview;
  final Set<int> selected;
}

class ImportNotifier extends Notifier<ImportState> {
  @override
  ImportState build() => const ImportIdle();

  ImportRepository get _repo => ref.read(importRepositoryProvider);

  static bool isSupportedFile(String name) {
    final dot = name.lastIndexOf('.');
    if (dot < 0) return false;
    return ImportRepository.allowedExtensions.contains(name.substring(dot + 1).toLowerCase());
  }

  /// Only `new` rows are pre-selected; `existing` can never be selected.
  static Set<int> defaultSelection(ImportPreviewDto preview) => {
        for (final r in preview.rows)
          if (r.status == ImportRowStatus.isNew) r.rowIndex,
      };

  Future<void> pickAndUpload() async {
    if (state is ImportPicking || state is ImportUploading || state is ImportConfirming) return;
    state = const ImportPicking();
    final PickedStatement? file;
    try {
      file = await ref.read(statementPickerProvider).pick();
    } catch (e) {
      if (ref.mounted) state = ImportError('Could not open the file: $e');
      return;
    }
    if (!ref.mounted) return;
    if (file == null) {
      state = const ImportIdle();
      return;
    }
    await upload(file);
  }

  Future<void> upload(PickedStatement file) async {
    if (!isSupportedFile(file.name)) {
      state = const ImportError('Unsupported file. Choose an .xls, .xlsx or .pdf statement.');
      return;
    }
    state = ImportUploading(file.name);
    try {
      final preview = await _repo.preview(file.name, file.bytes);
      if (!ref.mounted) return;
      state = ImportPreviewReady(preview, defaultSelection(preview));
    } catch (e) {
      if (ref.mounted) state = ImportError(AppException.from(e).message);
    }
  }

  void toggleRow(int rowIndex) {
    final s = state;
    if (s is! ImportPreviewReady) return;
    final row = s.preview.rows.where((r) => r.rowIndex == rowIndex).firstOrNull;
    if (row == null || row.status == ImportRowStatus.existing) return;
    final selected = {...s.selected};
    if (!selected.remove(rowIndex)) selected.add(rowIndex);
    state = ImportPreviewReady(s.preview, selected);
  }

  Future<void> confirm() async {
    final s = state;
    if (s is! ImportPreviewReady || s.selected.isEmpty) return;
    state = ImportConfirming(s.preview, s.selected);
    try {
      final result = await _repo.confirm(s.preview.previewId, s.selected);
      if (ref.mounted) state = ImportDone(result);
    } catch (e) {
      if (ref.mounted) {
        state = ImportError(AppException.from(e).message, preview: s.preview, selected: s.selected);
      }
    }
  }

  /// From an error that happened while confirming, return to the preview.
  void backToPreview() {
    final s = state;
    if (s is ImportError && s.preview != null) {
      state = ImportPreviewReady(s.preview!, s.selected);
    }
  }

  void reset() => state = const ImportIdle();
}

final importNotifierProvider = NotifierProvider<ImportNotifier, ImportState>(ImportNotifier.new);

/// Past imports from the local ImportBatches table (reactive).
/// Supported banks from `GET /banks`; the import screen shows their logos.
final supportedBanksProvider = FutureProvider.autoDispose<List<BankDto>>(
  (ref) => ref.watch(importRepositoryProvider).supportedBanks(),
  retry: (_, _) => null,
);

final importHistoryProvider = StreamProvider<List<ImportBatchEntry>>(
  (ref) => ref.watch(importRepositoryProvider).watchBatches(),
);
