import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../auth/auth_models.dart';
import '../sync/records_models.dart';

/// Gateway contract covering APP-13 / OpenAPI 3.1.0 morning journal routes.
abstract class MochiJournalGateway {
  MochiApiConfig get config;

  Future<JournalSummaryModel> upsertJournal({
    required String sessionToken,
    required String requestId,
    required String wakeDay,
    required String mood,
    int? bedAtMs,
    int? wakeAtMs,
    bool clearTimes = false,
    required int expectedVersion,
    required int consentVersion,
  });

  Future<JournalSummaryModel> moveJournal({
    required String sessionToken,
    required String requestId,
    required String journalId,
    required String fromWakeDay,
    required String toWakeDay,
    required int expectedVersion,
    String? mood,
    int? bedAtMs,
    int? wakeAtMs,
    bool clearTimes = false,
    required int consentVersion,
  });

  Future<DeleteRecordResponseModel> deleteJournal({
    required String sessionToken,
    required String requestId,
    required String journalId,
    required int expectedVersion,
  });

  void close();
}

/// Pure-Dart `dart:io` `HttpClient` journal gateway (zero third-party deps).
/// Fails closed when `MOCHI_API_BASE_URL` is unconfigured (APP-10 D4 / APP-14 D1).
class HttpMochiJournalGateway implements MochiJournalGateway {
  HttpMochiJournalGateway({
    MochiApiConfig? config,
    HttpClient? httpClient,
  })  : _config = config ?? MochiApiConfig.fromEnvironment(),
        _httpClient = httpClient ?? HttpClient(),
        _ownsClient = httpClient == null {
    _httpClient.connectionTimeout = _config.requestTimeout;
  }

  final MochiApiConfig _config;
  final HttpClient _httpClient;
  final bool _ownsClient;

  @override
  MochiApiConfig get config => _config;

  Future<Map<String, dynamic>> _requestJson({
    required String method,
    required String path,
    required String bearerToken,
    Map<String, Object?>? body,
    required Set<int> expectedStatuses,
  }) async {
    if (!_config.isConfigured) {
      throw const MochiApiError(
        statusCode: 503,
        code: 'AUTH_CHANNEL_DISABLED',
        message: '当前构建未配置服务端地址，晨记暂不支持云端保存。',
      );
    }

    final uri = _config.resolveApiUri(path);
    try {
      final request = await _httpClient
          .openUrl(method, uri)
          .timeout(_config.requestTimeout);
      request.followRedirects = false;
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      if (bearerToken.isNotEmpty) {
        request.headers.set(
          HttpHeaders.authorizationHeader,
          'Bearer $bearerToken',
        );
      }
      if (body != null) {
        request.headers.contentType = ContentType.json;
        request.add(utf8.encode(jsonEncode(body)));
      }
      final response = await request.close().timeout(_config.requestTimeout);
      final rawText = await response
          .transform(utf8.decoder)
          .join()
          .timeout(_config.requestTimeout);
      Object? decoded;
      if (rawText.trim().isNotEmpty) {
        try {
          decoded = jsonDecode(rawText);
        } catch (_) {
          decoded = null;
        }
      }

      if (!expectedStatuses.contains(response.statusCode)) {
        throw MochiApiError.fromHttpResponse(response.statusCode, decoded);
      }
      if (decoded is Map<String, dynamic>) {
        return decoded;
      }
      if (decoded is Map) {
        return Map<String, dynamic>.from(decoded);
      }
      throw const MochiApiError(
        statusCode: 503,
        code: 'SERVICE_UNAVAILABLE',
        message: '服务端返回数据格式异常，请稍后重试。',
        retryable: true,
      );
    } on MochiApiError {
      rethrow;
    } on TimeoutException {
      throw const MochiApiError(
        statusCode: 503,
        code: 'NETWORK_ERROR',
        message: '请求超时，请检查网络后重试。',
        retryable: true,
      );
    } on SocketException {
      throw const MochiApiError(
        statusCode: 503,
        code: 'NETWORK_ERROR',
        message: '无法连接到服务器，请检查网络后再试。',
        retryable: true,
      );
    } on HttpException {
      throw const MochiApiError(
        statusCode: 503,
        code: 'NETWORK_ERROR',
        message: '网络连接异常，请稍后再试。',
        retryable: true,
      );
    }
  }

  @override
  Future<JournalSummaryModel> upsertJournal({
    required String sessionToken,
    required String requestId,
    required String wakeDay,
    required String mood,
    int? bedAtMs,
    int? wakeAtMs,
    bool clearTimes = false,
    required int expectedVersion,
    required int consentVersion,
  }) async {
    final encodedDay = Uri.encodeComponent(wakeDay);
    final body = <String, Object?>{
      'requestId': requestId,
      'mood': mood,
      'clearTimes': clearTimes,
      'expectedVersion': expectedVersion,
      'consentVersion': consentVersion,
      if (!clearTimes && bedAtMs != null) 'bedAtMs': bedAtMs,
      if (!clearTimes && wakeAtMs != null) 'wakeAtMs': wakeAtMs,
    };
    final json = await _requestJson(
      method: 'PUT',
      path: '/api/v1/journals/$encodedDay',
      bearerToken: sessionToken,
      body: body,
      expectedStatuses: const <int>{200},
    );
    return JournalSummaryModel.fromJson(json);
  }

  @override
  Future<JournalSummaryModel> moveJournal({
    required String sessionToken,
    required String requestId,
    required String journalId,
    required String fromWakeDay,
    required String toWakeDay,
    required int expectedVersion,
    String? mood,
    int? bedAtMs,
    int? wakeAtMs,
    bool clearTimes = false,
    required int consentVersion,
  }) async {
    final encodedId = Uri.encodeComponent(journalId);
    final body = <String, Object?>{
      'requestId': requestId,
      'fromWakeDay': fromWakeDay,
      'toWakeDay': toWakeDay,
      'expectedVersion': expectedVersion,
      'clearTimes': clearTimes,
      'consentVersion': consentVersion,
      'mood': ?mood,
      if (!clearTimes && bedAtMs != null) 'bedAtMs': bedAtMs,
      if (!clearTimes && wakeAtMs != null) 'wakeAtMs': wakeAtMs,
    };
    final json = await _requestJson(
      method: 'POST',
      path: '/api/v1/journals/$encodedId/move',
      bearerToken: sessionToken,
      body: body,
      expectedStatuses: const <int>{200},
    );
    return JournalSummaryModel.fromJson(json);
  }

  @override
  Future<DeleteRecordResponseModel> deleteJournal({
    required String sessionToken,
    required String requestId,
    required String journalId,
    required int expectedVersion,
  }) async {
    final encodedId = Uri.encodeComponent(journalId);
    final json = await _requestJson(
      method: 'DELETE',
      path: '/api/v1/journals/$encodedId',
      bearerToken: sessionToken,
      body: <String, Object?>{
        'requestId': requestId,
        'expectedVersion': expectedVersion,
      },
      expectedStatuses: const <int>{200},
    );
    return DeleteRecordResponseModel.fromJson(json);
  }

  @override
  void close() {
    if (_ownsClient) {
      _httpClient.close(force: true);
    }
  }
}
