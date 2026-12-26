import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../auth/auth_models.dart';
import '../session/session_auth_state.dart';
import 'records_models.dart';

/// Gateway contract covering APP-11 / OpenAPI 3.1.0 activity, sleep session,
/// home summary, weekly workouts, cursor-paginated history, and wardrobe routes.
abstract class MochiRecordsGateway {
  MochiApiConfig get config;

  Future<ActivityConfirmResponseModel> createWorkout({
    required String sessionToken,
    required String requestId,
    required String workoutId,
    required String type,
    required int startAtMs,
    required int endedAtMs,
    required int totalSec,
    required int seconds,
    required String endReason,
    required int consentVersion,
    required String sourceEntry,
  });

  Future<DeleteRecordResponseModel> deleteWorkout({
    required String sessionToken,
    required String workoutId,
    required String requestId,
  });

  Future<ActivityConfirmResponseModel> createSleepSession({
    required String sessionToken,
    required String requestId,
    required String sessionId,
    required String trackId,
    required int startAtMs,
    required int endedAtMs,
    required int totalSec,
    required int seconds,
    required bool interrupted,
    required String endReason,
    required int consentVersion,
  });

  Future<DeleteRecordResponseModel> deleteSleepSession({
    required String sessionToken,
    required String sessionId,
    required String requestId,
  });

  Future<HomeSummaryModel> getHomeSummary({
    required String sessionToken,
    required String day,
  });

  Future<WeeklyWorkoutsModel> getWeeklyWorkouts({
    required String sessionToken,
    required String weekStart,
  });

  Future<RecordHistoryPageModel> listRecordHistory({
    required String sessionToken,
    required RecordHistoryCategory category,
    String? cursor,
    int limit = 20,
  });

  Future<WardrobeSummaryModel> equipOutfit({
    required String sessionToken,
    required String requestId,
    required String outfitId,
  });

  void close();
}

/// Pure-Dart `dart:io` `HttpClient` records gateway (zero third-party deps).
/// Fails closed when `MOCHI_API_BASE_URL` is unconfigured (APP-10 D4 / APP-12 D1).
class HttpMochiRecordsGateway implements MochiRecordsGateway {
  HttpMochiRecordsGateway({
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
        message: '当前构建未配置服务端地址，记录暂不支持云端同步。',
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
  Future<ActivityConfirmResponseModel> createWorkout({
    required String sessionToken,
    required String requestId,
    required String workoutId,
    required String type,
    required int startAtMs,
    required int endedAtMs,
    required int totalSec,
    required int seconds,
    required String endReason,
    required int consentVersion,
    required String sourceEntry,
  }) async {
    final json = await _requestJson(
      method: 'POST',
      path: '/api/v1/workouts',
      bearerToken: sessionToken,
      body: <String, Object?>{
        'requestId': requestId,
        'workoutId': workoutId,
        'type': type,
        'startAtMs': startAtMs,
        'endedAtMs': endedAtMs,
        'totalSec': totalSec,
        'seconds': seconds,
        'endReason': endReason,
        'consentVersion': consentVersion,
        'sourceEntry': sourceEntry,
      },
      expectedStatuses: const <int>{200},
    );
    return ActivityConfirmResponseModel.fromJson(json);
  }

  @override
  Future<DeleteRecordResponseModel> deleteWorkout({
    required String sessionToken,
    required String workoutId,
    required String requestId,
  }) async {
    final encodedId = Uri.encodeComponent(workoutId);
    final json = await _requestJson(
      method: 'DELETE',
      path: '/api/v1/workouts/$encodedId',
      bearerToken: sessionToken,
      body: <String, Object?>{'requestId': requestId},
      expectedStatuses: const <int>{200},
    );
    return DeleteRecordResponseModel.fromJson(json);
  }

  @override
  Future<ActivityConfirmResponseModel> createSleepSession({
    required String sessionToken,
    required String requestId,
    required String sessionId,
    required String trackId,
    required int startAtMs,
    required int endedAtMs,
    required int totalSec,
    required int seconds,
    required bool interrupted,
    required String endReason,
    required int consentVersion,
  }) async {
    final json = await _requestJson(
      method: 'POST',
      path: '/api/v1/sessions',
      bearerToken: sessionToken,
      body: <String, Object?>{
        'requestId': requestId,
        'sessionId': sessionId,
        'trackId': trackId,
        'startAtMs': startAtMs,
        'endedAtMs': endedAtMs,
        'totalSec': totalSec,
        'seconds': seconds,
        'interrupted': interrupted,
        'endReason': endReason,
        'consentVersion': consentVersion,
      },
      expectedStatuses: const <int>{200},
    );
    return ActivityConfirmResponseModel.fromJson(json);
  }

  @override
  Future<DeleteRecordResponseModel> deleteSleepSession({
    required String sessionToken,
    required String sessionId,
    required String requestId,
  }) async {
    final encodedId = Uri.encodeComponent(sessionId);
    final json = await _requestJson(
      method: 'DELETE',
      path: '/api/v1/sessions/$encodedId',
      bearerToken: sessionToken,
      body: <String, Object?>{'requestId': requestId},
      expectedStatuses: const <int>{200},
    );
    return DeleteRecordResponseModel.fromJson(json);
  }

  @override
  Future<HomeSummaryModel> getHomeSummary({
    required String sessionToken,
    required String day,
  }) async {
    final query = Uri(queryParameters: <String, String>{'day': day}).query;
    final json = await _requestJson(
      method: 'GET',
      path: '/api/v1/home/summary?$query',
      bearerToken: sessionToken,
      expectedStatuses: const <int>{200},
    );
    return HomeSummaryModel.fromJson(json);
  }

  @override
  Future<WeeklyWorkoutsModel> getWeeklyWorkouts({
    required String sessionToken,
    required String weekStart,
  }) async {
    final query =
        Uri(queryParameters: <String, String>{'weekStart': weekStart}).query;
    final json = await _requestJson(
      method: 'GET',
      path: '/api/v1/workouts/weekly?$query',
      bearerToken: sessionToken,
      expectedStatuses: const <int>{200},
    );
    return WeeklyWorkoutsModel.fromJson(json);
  }

  @override
  Future<RecordHistoryPageModel> listRecordHistory({
    required String sessionToken,
    required RecordHistoryCategory category,
    String? cursor,
    int limit = 20,
  }) async {
    final params = <String, String>{
      'category': category.wireValue,
      'limit': limit.clamp(1, 50).toString(),
      if (cursor != null && cursor.isNotEmpty) 'cursor': cursor,
    };
    final query = Uri(queryParameters: params).query;
    final json = await _requestJson(
      method: 'GET',
      path: '/api/v1/records/history?$query',
      bearerToken: sessionToken,
      expectedStatuses: const <int>{200},
    );
    return RecordHistoryPageModel.fromJson(json);
  }

  @override
  Future<WardrobeSummaryModel> equipOutfit({
    required String sessionToken,
    required String requestId,
    required String outfitId,
  }) async {
    final json = await _requestJson(
      method: 'PUT',
      path: '/api/v1/me/wardrobe/equipped',
      bearerToken: sessionToken,
      body: <String, Object?>{
        'requestId': requestId,
        'outfitId': outfitId,
      },
      expectedStatuses: const <int>{200},
    );
    return WardrobeSummaryModel.fromJson(json);
  }

  @override
  void close() {
    if (_ownsClient) {
      _httpClient.close(force: true);
    }
  }
}
