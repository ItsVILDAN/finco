// DTOs mirroring docs/API.md (snake_case JSON).
import 'package:json_annotation/json_annotation.dart';

import '../models/enums.dart';

part 'dto.g.dart';

// ---------------------------------------------------------------------------
// Converters

String _idToString(Object? v) => '$v';

/// `date` is a naive local timestamp: "2026-11-03T14:22:00".
DateTime parseNaiveDate(String s) {
  final d = DateTime.parse(s);
  return d.isUtc ? d.toLocal() : d;
}

String formatNaiveDate(DateTime d) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${d.year.toString().padLeft(4, '0')}-${two(d.month)}-${two(d.day)}'
      'T${two(d.hour)}:${two(d.minute)}:${two(d.second)}';
}

/// `updated_at` / `generated_at` are UTC instants: "2026-11-03T14:22:00Z".
DateTime parseInstant(String s) {
  final d = DateTime.parse(s);
  // Treat a timestamp without offset as UTC.
  final utc = d.isUtc ? d : DateTime.utc(d.year, d.month, d.day, d.hour, d.minute, d.second,
      d.millisecond, d.microsecond);
  return utc.toLocal();
}

String formatInstant(DateTime d) {
  final u = d.toUtc();
  return '${formatNaiveDate(u)}Z';
}

// ---------------------------------------------------------------------------
// Auth

@JsonSerializable(fieldRename: FieldRename.snake)
class CredentialsRequest {
  const CredentialsRequest({required this.email, required this.password});
  final String email;
  final String password;

  factory CredentialsRequest.fromJson(Map<String, dynamic> json) =>
      _$CredentialsRequestFromJson(json);
  Map<String, dynamic> toJson() => _$CredentialsRequestToJson(this);
}

@JsonSerializable(fieldRename: FieldRename.snake)
class RefreshRequest {
  const RefreshRequest({required this.refreshToken});
  final String refreshToken;

  factory RefreshRequest.fromJson(Map<String, dynamic> json) => _$RefreshRequestFromJson(json);
  Map<String, dynamic> toJson() => _$RefreshRequestToJson(this);
}

@JsonSerializable(fieldRename: FieldRename.snake)
class TokenPairDto {
  const TokenPairDto({
    required this.accessToken,
    required this.refreshToken,
    this.tokenType = 'bearer',
    this.expiresIn = 0,
  });
  final String accessToken;
  final String refreshToken;
  final String tokenType;
  final int expiresIn;

  factory TokenPairDto.fromJson(Map<String, dynamic> json) => _$TokenPairDtoFromJson(json);
  Map<String, dynamic> toJson() => _$TokenPairDtoToJson(this);
}

@JsonSerializable(fieldRename: FieldRename.snake)
class UserDto {
  const UserDto({required this.id, required this.email});

  /// The contract doesn't fix the id type (int or uuid) — normalised to String.
  @JsonKey(fromJson: _idToString)
  final String id;
  final String email;

  factory UserDto.fromJson(Map<String, dynamic> json) => _$UserDtoFromJson(json);
  Map<String, dynamic> toJson() => _$UserDtoToJson(this);
}

// ---------------------------------------------------------------------------
// Transactions

@JsonSerializable(fieldRename: FieldRename.snake, explicitToJson: true)
class TransactionDto {
  const TransactionDto({
    required this.id,
    required this.type,
    required this.amountMinor,
    this.currency = 'KGS',
    this.categoryName,
    this.description = '',
    required this.date,
    required this.source,
    this.externalId,
    this.fingerprint,
    required this.updatedAt,
  });

  @JsonKey(fromJson: _idToString)
  final String id;
  final TransactionType type;
  final int amountMinor;
  final String currency;
  final String? categoryName;
  final String description;
  @JsonKey(fromJson: parseNaiveDate, toJson: formatNaiveDate)
  final DateTime date;
  final TransactionSource source;
  final String? externalId;
  final String? fingerprint;
  @JsonKey(fromJson: parseInstant, toJson: formatInstant)
  final DateTime updatedAt;

  factory TransactionDto.fromJson(Map<String, dynamic> json) => _$TransactionDtoFromJson(json);
  Map<String, dynamic> toJson() => _$TransactionDtoToJson(this);
}

@JsonSerializable(fieldRename: FieldRename.snake, explicitToJson: true)
class TransactionListDto {
  const TransactionListDto({required this.transactions, required this.serverTime});
  final List<TransactionDto> transactions;

  /// Kept as the raw string so it can be echoed back as `updated_since`.
  final String serverTime;

  factory TransactionListDto.fromJson(Map<String, dynamic> json) =>
      _$TransactionListDtoFromJson(json);
  Map<String, dynamic> toJson() => _$TransactionListDtoToJson(this);
}

@JsonSerializable(fieldRename: FieldRename.snake, explicitToJson: true)
class SyncRequestDto {
  const SyncRequestDto({required this.transactions});
  final List<TransactionDto> transactions;

  factory SyncRequestDto.fromJson(Map<String, dynamic> json) => _$SyncRequestDtoFromJson(json);
  Map<String, dynamic> toJson() => _$SyncRequestDtoToJson(this);
}

@JsonSerializable(fieldRename: FieldRename.snake)
class SyncResponseDto {
  const SyncResponseDto({required this.syncedIds, required this.serverTime});
  final List<String> syncedIds;
  final String serverTime;

  factory SyncResponseDto.fromJson(Map<String, dynamic> json) => _$SyncResponseDtoFromJson(json);
  Map<String, dynamic> toJson() => _$SyncResponseDtoToJson(this);
}

// ---------------------------------------------------------------------------
// Imports

enum ImportRowStatus {
  @JsonValue('new')
  isNew,
  @JsonValue('existing')
  existing,
  @JsonValue('conflict')
  conflict,
}

@JsonSerializable(fieldRename: FieldRename.snake)
class ImportRowDto {
  const ImportRowDto({
    required this.rowIndex,
    required this.date,
    this.description = '',
    required this.amountMinor,
    this.currency = 'KGS',
    required this.type,
    this.categoryName,
    this.externalId,
    this.fingerprint,
    required this.status,
    this.matchedTransactionId,
  });

  final int rowIndex;
  @JsonKey(fromJson: parseNaiveDate, toJson: formatNaiveDate)
  final DateTime date;
  final String description;
  final int amountMinor;
  final String currency;
  final TransactionType type;
  /// Category suggested by the server's bank rules (e.g. "Transport").
  final String? categoryName;
  final String? externalId;
  final String? fingerprint;
  final ImportRowStatus status;
  final String? matchedTransactionId;

  factory ImportRowDto.fromJson(Map<String, dynamic> json) => _$ImportRowDtoFromJson(json);
  Map<String, dynamic> toJson() => _$ImportRowDtoToJson(this);
}

@JsonSerializable()
class ImportSummaryDto {
  const ImportSummaryDto({this.newCount = 0, this.existingCount = 0, this.conflictCount = 0});

  @JsonKey(name: 'new')
  final int newCount;
  @JsonKey(name: 'existing')
  final int existingCount;
  @JsonKey(name: 'conflict')
  final int conflictCount;

  factory ImportSummaryDto.fromJson(Map<String, dynamic> json) =>
      _$ImportSummaryDtoFromJson(json);
  Map<String, dynamic> toJson() => _$ImportSummaryDtoToJson(this);
}

@JsonSerializable(fieldRename: FieldRename.snake, explicitToJson: true)
class ImportPreviewDto {
  const ImportPreviewDto({
    required this.previewId,
    required this.fileName,
    this.bank = 'mbank',
    required this.rows,
    required this.summary,
  });

  @JsonKey(fromJson: _idToString)
  final String previewId;
  final String fileName;
  final String bank;
  final List<ImportRowDto> rows;
  final ImportSummaryDto summary;

  factory ImportPreviewDto.fromJson(Map<String, dynamic> json) =>
      _$ImportPreviewDtoFromJson(json);
  Map<String, dynamic> toJson() => _$ImportPreviewDtoToJson(this);
}

@JsonSerializable(fieldRename: FieldRename.snake)
class ConfirmImportRequest {
  const ConfirmImportRequest({required this.acceptedRowIndexes});
  final List<int> acceptedRowIndexes;

  factory ConfirmImportRequest.fromJson(Map<String, dynamic> json) =>
      _$ConfirmImportRequestFromJson(json);
  Map<String, dynamic> toJson() => _$ConfirmImportRequestToJson(this);
}

@JsonSerializable(fieldRename: FieldRename.snake, explicitToJson: true)
class ConfirmImportResponse {
  const ConfirmImportResponse({
    required this.batchId,
    required this.fileName,
    required this.imported,
    required this.summary,
  });

  @JsonKey(fromJson: _idToString)
  final String batchId;
  final String fileName;
  final List<TransactionDto> imported;
  final ImportSummaryDto summary;

  factory ConfirmImportResponse.fromJson(Map<String, dynamic> json) =>
      _$ConfirmImportResponseFromJson(json);
  Map<String, dynamic> toJson() => _$ConfirmImportResponseToJson(this);
}

@JsonSerializable(fieldRename: FieldRename.snake)
class ImportBatchDto {
  const ImportBatchDto({
    required this.id,
    required this.fileName,
    required this.importedAt,
    this.newCount = 0,
    this.existingCount = 0,
    this.conflictCount = 0,
  });

  @JsonKey(fromJson: _idToString)
  final String id;
  final String fileName;
  @JsonKey(fromJson: parseInstant, toJson: formatInstant)
  final DateTime importedAt;
  final int newCount;
  final int existingCount;
  final int conflictCount;

  factory ImportBatchDto.fromJson(Map<String, dynamic> json) => _$ImportBatchDtoFromJson(json);
  Map<String, dynamic> toJson() => _$ImportBatchDtoToJson(this);
}

@JsonSerializable(explicitToJson: true)
class ImportBatchListDto {
  const ImportBatchListDto({required this.batches});
  final List<ImportBatchDto> batches;

  factory ImportBatchListDto.fromJson(Map<String, dynamic> json) =>
      _$ImportBatchListDtoFromJson(json);
  Map<String, dynamic> toJson() => _$ImportBatchListDtoToJson(this);
}

// ---------------------------------------------------------------------------
// AI assistant

@JsonSerializable(fieldRename: FieldRename.snake, includeIfNull: false)
class AnalyzeRequestDto {
  const AnalyzeRequestDto({
    required this.from,
    required this.to,
    this.question,
    this.forceRefresh = false,
  });

  /// "YYYY-MM-DD"
  final String from;

  /// "YYYY-MM-DD"
  final String to;
  final String? question;
  final bool forceRefresh;

  factory AnalyzeRequestDto.fromJson(Map<String, dynamic> json) =>
      _$AnalyzeRequestDtoFromJson(json);
  Map<String, dynamic> toJson() => _$AnalyzeRequestDtoToJson(this);
}

@JsonSerializable(fieldRename: FieldRename.snake)
class AnalyzeResponseDto {
  const AnalyzeResponseDto({required this.summary, this.cached = false, required this.generatedAt});
  final String summary;
  final bool cached;

  /// Raw ISO timestamp from the server.
  final String generatedAt;

  factory AnalyzeResponseDto.fromJson(Map<String, dynamic> json) =>
      _$AnalyzeResponseDtoFromJson(json);
  Map<String, dynamic> toJson() => _$AnalyzeResponseDtoToJson(this);
}

// ---------------------------------------------------------------------------
// Supported banks

@JsonSerializable(fieldRename: FieldRename.snake)
class BankDto {
  const BankDto({
    required this.id,
    required this.name,
    required this.country,
    required this.formats,
    required this.logoUrl,
  });

  final String id;
  final String name;
  final String country;
  final List<String> formats;

  /// Absolute URL of a PNG logo served by the backend.
  final String logoUrl;

  factory BankDto.fromJson(Map<String, dynamic> json) => _$BankDtoFromJson(json);
  Map<String, dynamic> toJson() => _$BankDtoToJson(this);
}
