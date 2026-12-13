import 'package:dio/dio.dart';
import 'package:retrofit/retrofit.dart';

import 'dto.dart';

export 'dto.dart';

part 'finco_api.g.dart';

/// Retrofit client for the Finco backend (docs/API.md). The base URL comes
/// from the injected [Dio] (see `dioProvider`).
@RestApi()
abstract class FincoApi {
  factory FincoApi(Dio dio, {String? baseUrl}) = _FincoApi;

  // Auth
  @POST('/auth/register')
  Future<UserDto> register(@Body() CredentialsRequest body);

  @POST('/auth/login')
  Future<TokenPairDto> login(@Body() CredentialsRequest body);

  @POST('/auth/refresh')
  Future<TokenPairDto> refresh(@Body() RefreshRequest body);

  @POST('/auth/logout')
  Future<void> logout(@Body() RefreshRequest body);

  @GET('/auth/me')
  Future<UserDto> me();

  // Transactions / sync
  @GET('/transactions')
  Future<TransactionListDto> getTransactions({@Query('updated_since') String? updatedSince});

  @POST('/transactions/sync')
  Future<SyncResponseDto> syncTransactions(@Body() SyncRequestDto body);

  @DELETE('/transactions/{id}')
  Future<void> deleteTransaction(@Path('id') String id);

  // Supported banks (public)
  @GET('/banks')
  Future<List<BankDto>> getBanks();

  // Statement import
  @POST('/imports/preview')
  @MultiPart()
  Future<ImportPreviewDto> previewImport(@Part(name: 'file') MultipartFile file);

  @POST('/imports/{previewId}/confirm')
  Future<ConfirmImportResponse> confirmImport(
    @Path('previewId') String previewId,
    @Body() ConfirmImportRequest body,
  );

  @GET('/imports')
  Future<ImportBatchListDto> getImports();

  // AI assistant
  @POST('/assistant/analyze')
  Future<AnalyzeResponseDto> analyze(@Body() AnalyzeRequestDto body);
}
