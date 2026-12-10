import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/import_repository.dart';

class PickedStatement {
  const PickedStatement({required this.name, required this.bytes});
  final String name;
  final Uint8List bytes;
}

/// Wraps the platform file picker so the notifier can be unit tested.
class StatementPicker {
  const StatementPicker();

  /// Returns null if the user cancelled.
  Future<PickedStatement?> pick() async {
    final files = await FilePicker.pickFiles(
      dialogTitle: 'Choose a bank statement',
      type: FileType.custom,
      allowedExtensions: ImportRepository.allowedExtensions,
    );
    if (files.isEmpty) return null;
    final file = files.first;
    return PickedStatement(name: file.name, bytes: await file.readAsBytes());
  }
}

final statementPickerProvider = Provider<StatementPicker>((ref) => const StatementPicker());
