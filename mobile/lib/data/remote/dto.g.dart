// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'dto.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

CredentialsRequest _$CredentialsRequestFromJson(Map<String, dynamic> json) =>
    CredentialsRequest(
      email: json['email'] as String,
      password: json['password'] as String,
    );

Map<String, dynamic> _$CredentialsRequestToJson(CredentialsRequest instance) =>
    <String, dynamic>{'email': instance.email, 'password': instance.password};

RefreshRequest _$RefreshRequestFromJson(Map<String, dynamic> json) =>
    RefreshRequest(refreshToken: json['refresh_token'] as String);

Map<String, dynamic> _$RefreshRequestToJson(RefreshRequest instance) =>
    <String, dynamic>{'refresh_token': instance.refreshToken};

TokenPairDto _$TokenPairDtoFromJson(Map<String, dynamic> json) => TokenPairDto(
  accessToken: json['access_token'] as String,
  refreshToken: json['refresh_token'] as String,
  tokenType: json['token_type'] as String? ?? 'bearer',
  expiresIn: (json['expires_in'] as num?)?.toInt() ?? 0,
);

Map<String, dynamic> _$TokenPairDtoToJson(TokenPairDto instance) =>
    <String, dynamic>{
      'access_token': instance.accessToken,
      'refresh_token': instance.refreshToken,
      'token_type': instance.tokenType,
      'expires_in': instance.expiresIn,
    };

UserDto _$UserDtoFromJson(Map<String, dynamic> json) =>
    UserDto(id: _idToString(json['id']), email: json['email'] as String);

Map<String, dynamic> _$UserDtoToJson(UserDto instance) => <String, dynamic>{
  'id': instance.id,
  'email': instance.email,
};

TransactionDto _$TransactionDtoFromJson(Map<String, dynamic> json) =>
    TransactionDto(
      id: _idToString(json['id']),
      type: $enumDecode(_$TransactionTypeEnumMap, json['type']),
      amountMinor: (json['amount_minor'] as num).toInt(),
      currency: json['currency'] as String? ?? 'KGS',
      categoryName: json['category_name'] as String?,
      description: json['description'] as String? ?? '',
      date: parseNaiveDate(json['date'] as String),
      source: $enumDecode(_$TransactionSourceEnumMap, json['source']),
      externalId: json['external_id'] as String?,
      fingerprint: json['fingerprint'] as String?,
      updatedAt: parseInstant(json['updated_at'] as String),
    );

Map<String, dynamic> _$TransactionDtoToJson(TransactionDto instance) =>
    <String, dynamic>{
      'id': instance.id,
      'type': _$TransactionTypeEnumMap[instance.type]!,
      'amount_minor': instance.amountMinor,
      'currency': instance.currency,
      'category_name': instance.categoryName,
      'description': instance.description,
      'date': formatNaiveDate(instance.date),
      'source': _$TransactionSourceEnumMap[instance.source]!,
      'external_id': instance.externalId,
      'fingerprint': instance.fingerprint,
      'updated_at': formatInstant(instance.updatedAt),
    };

const _$TransactionTypeEnumMap = {
  TransactionType.income: 'income',
  TransactionType.expense: 'expense',
};

const _$TransactionSourceEnumMap = {
  TransactionSource.manual: 'manual',
  TransactionSource.imported: 'imported',
};

TransactionListDto _$TransactionListDtoFromJson(Map<String, dynamic> json) =>
    TransactionListDto(
      transactions: (json['transactions'] as List<dynamic>)
          .map((e) => TransactionDto.fromJson(e as Map<String, dynamic>))
          .toList(),
      serverTime: json['server_time'] as String,
    );

Map<String, dynamic> _$TransactionListDtoToJson(TransactionListDto instance) =>
    <String, dynamic>{
      'transactions': instance.transactions.map((e) => e.toJson()).toList(),
      'server_time': instance.serverTime,
    };

SyncRequestDto _$SyncRequestDtoFromJson(Map<String, dynamic> json) =>
    SyncRequestDto(
      transactions: (json['transactions'] as List<dynamic>)
          .map((e) => TransactionDto.fromJson(e as Map<String, dynamic>))
          .toList(),
    );

Map<String, dynamic> _$SyncRequestDtoToJson(SyncRequestDto instance) =>
    <String, dynamic>{
      'transactions': instance.transactions.map((e) => e.toJson()).toList(),
    };

SyncResponseDto _$SyncResponseDtoFromJson(Map<String, dynamic> json) =>
    SyncResponseDto(
      syncedIds: (json['synced_ids'] as List<dynamic>)
          .map((e) => e as String)
          .toList(),
      serverTime: json['server_time'] as String,
    );

Map<String, dynamic> _$SyncResponseDtoToJson(SyncResponseDto instance) =>
    <String, dynamic>{
      'synced_ids': instance.syncedIds,
      'server_time': instance.serverTime,
    };

ImportRowDto _$ImportRowDtoFromJson(Map<String, dynamic> json) => ImportRowDto(
  rowIndex: (json['row_index'] as num).toInt(),
  date: parseNaiveDate(json['date'] as String),
  description: json['description'] as String? ?? '',
  amountMinor: (json['amount_minor'] as num).toInt(),
  currency: json['currency'] as String? ?? 'KGS',
  type: $enumDecode(_$TransactionTypeEnumMap, json['type']),
  categoryName: json['category_name'] as String?,
  externalId: json['external_id'] as String?,
  fingerprint: json['fingerprint'] as String?,
  status: $enumDecode(_$ImportRowStatusEnumMap, json['status']),
  matchedTransactionId: json['matched_transaction_id'] as String?,
);

Map<String, dynamic> _$ImportRowDtoToJson(ImportRowDto instance) =>
    <String, dynamic>{
      'row_index': instance.rowIndex,
      'date': formatNaiveDate(instance.date),
      'description': instance.description,
      'amount_minor': instance.amountMinor,
      'currency': instance.currency,
      'type': _$TransactionTypeEnumMap[instance.type]!,
      'category_name': instance.categoryName,
      'external_id': instance.externalId,
      'fingerprint': instance.fingerprint,
      'status': _$ImportRowStatusEnumMap[instance.status]!,
      'matched_transaction_id': instance.matchedTransactionId,
    };

const _$ImportRowStatusEnumMap = {
  ImportRowStatus.isNew: 'new',
  ImportRowStatus.existing: 'existing',
  ImportRowStatus.conflict: 'conflict',
};

ImportSummaryDto _$ImportSummaryDtoFromJson(Map<String, dynamic> json) =>
    ImportSummaryDto(
      newCount: (json['new'] as num?)?.toInt() ?? 0,
      existingCount: (json['existing'] as num?)?.toInt() ?? 0,
      conflictCount: (json['conflict'] as num?)?.toInt() ?? 0,
    );

Map<String, dynamic> _$ImportSummaryDtoToJson(ImportSummaryDto instance) =>
    <String, dynamic>{
      'new': instance.newCount,
      'existing': instance.existingCount,
      'conflict': instance.conflictCount,
    };

ImportPreviewDto _$ImportPreviewDtoFromJson(Map<String, dynamic> json) =>
    ImportPreviewDto(
      previewId: _idToString(json['preview_id']),
      fileName: json['file_name'] as String,
      bank: json['bank'] as String? ?? 'mbank',
      rows: (json['rows'] as List<dynamic>)
          .map((e) => ImportRowDto.fromJson(e as Map<String, dynamic>))
          .toList(),
      summary: ImportSummaryDto.fromJson(
        json['summary'] as Map<String, dynamic>,
      ),
    );

Map<String, dynamic> _$ImportPreviewDtoToJson(ImportPreviewDto instance) =>
    <String, dynamic>{
      'preview_id': instance.previewId,
      'file_name': instance.fileName,
      'bank': instance.bank,
      'rows': instance.rows.map((e) => e.toJson()).toList(),
      'summary': instance.summary.toJson(),
    };

ConfirmImportRequest _$ConfirmImportRequestFromJson(
  Map<String, dynamic> json,
) => ConfirmImportRequest(
  acceptedRowIndexes: (json['accepted_row_indexes'] as List<dynamic>)
      .map((e) => (e as num).toInt())
      .toList(),
);

Map<String, dynamic> _$ConfirmImportRequestToJson(
  ConfirmImportRequest instance,
) => <String, dynamic>{'accepted_row_indexes': instance.acceptedRowIndexes};

ConfirmImportResponse _$ConfirmImportResponseFromJson(
  Map<String, dynamic> json,
) => ConfirmImportResponse(
  batchId: _idToString(json['batch_id']),
  fileName: json['file_name'] as String,
  imported: (json['imported'] as List<dynamic>)
      .map((e) => TransactionDto.fromJson(e as Map<String, dynamic>))
      .toList(),
  summary: ImportSummaryDto.fromJson(json['summary'] as Map<String, dynamic>),
);

Map<String, dynamic> _$ConfirmImportResponseToJson(
  ConfirmImportResponse instance,
) => <String, dynamic>{
  'batch_id': instance.batchId,
  'file_name': instance.fileName,
  'imported': instance.imported.map((e) => e.toJson()).toList(),
  'summary': instance.summary.toJson(),
};

ImportBatchDto _$ImportBatchDtoFromJson(Map<String, dynamic> json) =>
    ImportBatchDto(
      id: _idToString(json['id']),
      fileName: json['file_name'] as String,
      importedAt: parseInstant(json['imported_at'] as String),
      newCount: (json['new_count'] as num?)?.toInt() ?? 0,
      existingCount: (json['existing_count'] as num?)?.toInt() ?? 0,
      conflictCount: (json['conflict_count'] as num?)?.toInt() ?? 0,
    );

Map<String, dynamic> _$ImportBatchDtoToJson(ImportBatchDto instance) =>
    <String, dynamic>{
      'id': instance.id,
      'file_name': instance.fileName,
      'imported_at': formatInstant(instance.importedAt),
      'new_count': instance.newCount,
      'existing_count': instance.existingCount,
      'conflict_count': instance.conflictCount,
    };

ImportBatchListDto _$ImportBatchListDtoFromJson(Map<String, dynamic> json) =>
    ImportBatchListDto(
      batches: (json['batches'] as List<dynamic>)
          .map((e) => ImportBatchDto.fromJson(e as Map<String, dynamic>))
          .toList(),
    );

Map<String, dynamic> _$ImportBatchListDtoToJson(ImportBatchListDto instance) =>
    <String, dynamic>{
      'batches': instance.batches.map((e) => e.toJson()).toList(),
    };

AnalyzeRequestDto _$AnalyzeRequestDtoFromJson(Map<String, dynamic> json) =>
    AnalyzeRequestDto(
      from: json['from'] as String,
      to: json['to'] as String,
      question: json['question'] as String?,
      forceRefresh: json['force_refresh'] as bool? ?? false,
    );

Map<String, dynamic> _$AnalyzeRequestDtoToJson(AnalyzeRequestDto instance) =>
    <String, dynamic>{
      'from': instance.from,
      'to': instance.to,
      'question': ?instance.question,
      'force_refresh': instance.forceRefresh,
    };

AnalyzeResponseDto _$AnalyzeResponseDtoFromJson(Map<String, dynamic> json) =>
    AnalyzeResponseDto(
      summary: json['summary'] as String,
      cached: json['cached'] as bool? ?? false,
      generatedAt: json['generated_at'] as String,
    );

Map<String, dynamic> _$AnalyzeResponseDtoToJson(AnalyzeResponseDto instance) =>
    <String, dynamic>{
      'summary': instance.summary,
      'cached': instance.cached,
      'generated_at': instance.generatedAt,
    };

BankDto _$BankDtoFromJson(Map<String, dynamic> json) => BankDto(
  id: json['id'] as String,
  name: json['name'] as String,
  country: json['country'] as String,
  formats: (json['formats'] as List<dynamic>).map((e) => e as String).toList(),
  logoUrl: json['logo_url'] as String,
);

Map<String, dynamic> _$BankDtoToJson(BankDto instance) => <String, dynamic>{
  'id': instance.id,
  'name': instance.name,
  'country': instance.country,
  'formats': instance.formats,
  'logo_url': instance.logoUrl,
};
