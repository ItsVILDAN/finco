import 'dart:convert';

import 'package:finco/data/models/enums.dart';
import 'package:finco/data/remote/dto.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('DTOs match docs/API.md', () {
    test('ImportPreview example round-trips', () {
      const raw = '''
{
  "preview_id": "3f1c2a7e-0000-4000-8000-000000000001", "file_name": "statement.xlsx", "bank": "mbank",
  "rows": [{
    "row_index": 0, "date": "2026-11-03T14:22:00", "description": "Globus", "amount_minor": 50000,
    "currency": "KGS", "type": "expense", "category_name": null, "external_id": null, "fingerprint": "abc123",
    "status": "new", "matched_transaction_id": null
  }, {
    "row_index": 1, "date": "2026-11-04T09:00:00", "description": "Salary", "amount_minor": 9000000,
    "currency": "KGS", "type": "income", "category_name": null, "external_id": "TX-1", "fingerprint": "def456",
    "status": "existing", "matched_transaction_id": "t-1"
  }, {
    "row_index": 2, "date": "2026-11-05T10:00:00", "description": "Taxi", "amount_minor": 25000,
    "currency": "KGS", "type": "expense", "category_name": null, "external_id": null, "fingerprint": "ghi789",
    "status": "conflict", "matched_transaction_id": "t-2"
  }],
  "summary": {"new": 10, "existing": 4, "conflict": 1}
}''';
      final json = jsonDecode(raw) as Map<String, dynamic>;
      final dto = ImportPreviewDto.fromJson(json);

      expect(dto.previewId, '3f1c2a7e-0000-4000-8000-000000000001');
      expect(dto.rows, hasLength(3));
      expect(dto.rows[0].status, ImportRowStatus.isNew);
      expect(dto.rows[1].status, ImportRowStatus.existing);
      expect(dto.rows[2].status, ImportRowStatus.conflict);
      expect(dto.rows[1].type, TransactionType.income);
      expect(dto.rows[0].date, DateTime(2026, 11, 3, 14, 22));
      expect(dto.summary.newCount, 10);
      expect(dto.summary.conflictCount, 1);

      // Serialising gives back exactly the contract JSON.
      expect(jsonDecode(jsonEncode(dto.toJson())), json);
    });

    test('Transaction example round-trips with snake_case keys', () {
      final json = {
        'id': 'a1b2',
        'type': 'expense',
        'amount_minor': 12345,
        'currency': 'KGS',
        'category_name': 'Food',
        'description': 'Lunch',
        'date': '2026-11-03T14:22:00',
        'source': 'imported',
        'external_id': null,
        'fingerprint': 'f00d',
        'updated_at': '2026-11-03T14:22:00Z',
      };
      final dto = TransactionDto.fromJson(json);
      expect(dto.source, TransactionSource.imported);
      expect(dto.amountMinor, 12345);
      expect(dto.updatedAt.toUtc(), DateTime.utc(2026, 11, 3, 14, 22));
      expect(dto.toJson(), json);
    });

    test('TokenPair, user and analyze request', () {
      final pair = TokenPairDto.fromJson({
        'access_token': 'a',
        'refresh_token': 'r',
        'token_type': 'bearer',
        'expires_in': 900,
      });
      expect(pair.expiresIn, 900);
      expect(UserDto.fromJson({'id': 7, 'email': 'x@y.z'}).id, '7');
      expect(
        const AnalyzeRequestDto(from: '2026-11-01', to: '2026-11-30').toJson(),
        {'from': '2026-11-01', 'to': '2026-11-30', 'force_refresh': false},
      );
      expect(const ConfirmImportRequest(acceptedRowIndexes: [0, 2]).toJson(),
          {'accepted_row_indexes': [0, 2]});
    });
  });
}
