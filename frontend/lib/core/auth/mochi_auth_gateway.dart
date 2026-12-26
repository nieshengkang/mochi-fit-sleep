import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../session/session_auth_state.dart';
import 'auth_models.dart';

/// Gateway contract covering all APP-09 / OpenAPI 3.1.0 auth, session, consent,
/// recovery-email, WeChat challenge, Apple exchange, and account deletion routes.
abstract class MochiAuthGateway {
  MochiApiConfig get config;

  Future<MeResponseModel> getMe({required String sessionToken});

  Future<bool> logout({
    required String sessionToken,
    required String requestId,
  });

  Future<ConsentSnapshotModel> updateConsent({
    required String sessionToken,
    required String requestId,
    required bool saveEnabled,
    required String policyVersion,
    int? expectedConsentVersion,
  });

  Future<DeletionRequestRecord> createDeletionRequest({
    required String sessionToken,
    required String requestId,
    required String confirmText,
    required String policyVersion,
  });

  Future<DeletionStatusResponseModel> getDeletionRequestStatus({
    required String deletionRequestId,
    required String statusToken,
  });

  Future<AuthSessionResponseModel> registerPassword({
    required String requestId,
    required String username,
    required String password,
    required String acceptedPolicyVersion,
  });

  Future<AuthSessionResponseModel> loginPassword({
    required String username,
    required String password,
  });

  Future<bool> changePassword({
    required String sessionToken,
    required String requestId,
    required String currentPassword,
    required String newPassword,
  });

  Future<bool> requestEmailBind({
    required String sessionToken,
    required String requestId,
    required String email,
  });

  Future<bool> verifyBoundEmail({
    required String verifyToken,
  });

  Future<bool> requestPasswordReset({
    required String email,
  });

  Future<bool> confirmPasswordReset({
    required String requestId,
    required String resetToken,
    required String newPassword,
  });

  Future<WechatChallengeCreateResult> createWechatChallenge({
    required String requestId,
    required String deviceBindingHash,
  });

  Future<WechatChallengeStatusResult> cancelWechatChallenge({
    required String challengeId,
    required String challengeSecret,
    required String deviceBindingHash,
  });

  Future<AuthSessionResponseModel> exchangeWechatChallenge({
    required String challengeId,
    required String challengeSecret,
    required String deviceBindingHash,
    required String acceptedPolicyVersion,
  });

  Future<AuthSessionResponseModel> exchangeAppleIdentity({
    required String identityToken,
    required String nonce,
    required String acceptedPolicyVersion,
  });

  void close();
}

/// Pure-Dart `dart:io` `HttpClient` gateway (zero third-party network packages).
/// Fails closed when `MOCHI_API_BASE_URL` is not configured (APP-10 D4).
class HttpMochiAuthGateway implements MochiAuthGateway {
  HttpMochiAuthGateway({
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
    String? bearerToken,
    Map<String, Object?>? body,
    required Set<int> expectedStatuses,
  }) async {
    if (!_config.isConfigured) {
      throw const MochiApiError(
        statusCode: 503,
        code: 'AUTH_CHANNEL_DISABLED',
        message: '当前构建未配置服务端地址，请继续使用游客模式或使用测试环境配置启动。',
      );
    }

    final uri = _config.resolveApiUri(path);
    try {
      final request = await _httpClient
          .openUrl(method, uri)
          .timeout(_config.requestTimeout);
      request.followRedirects = false;
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      if (bearerToken != null && bearerToken.isNotEmpty) {
        request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $bearerToken');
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
      throw MochiApiError(
        statusCode: response.statusCode,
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
  Future<MeResponseModel> getMe({required String sessionToken}) async {
    final json = await _requestJson(
      method: 'GET',
      path: '/api/v1/me',
      bearerToken: sessionToken,
      expectedStatuses: const <int>{200},
    );
    return MeResponseModel.fromJson(json);
  }

  @override
  Future<bool> logout({
    required String sessionToken,
    required String requestId,
  }) async {
    final json = await _requestJson(
      method: 'POST',
      path: '/api/v1/auth/logout',
      bearerToken: sessionToken,
      body: <String, Object?>{'requestId': requestId},
      expectedStatuses: const <int>{200},
    );
    return json['loggedOut'] == true;
  }

  @override
  Future<ConsentSnapshotModel> updateConsent({
    required String sessionToken,
    required String requestId,
    required bool saveEnabled,
    required String policyVersion,
    int? expectedConsentVersion,
  }) async {
    final payload = <String, Object?>{
      'requestId': requestId,
      'saveEnabled': saveEnabled,
      'policyVersion': policyVersion,
      'expectedConsentVersion': ?expectedConsentVersion,
    };
    final json = await _requestJson(
      method: 'PUT',
      path: '/api/v1/me/consent',
      bearerToken: sessionToken,
      body: payload,
      expectedStatuses: const <int>{200},
    );
    return ConsentSnapshotModel.fromJson(json);
  }

  @override
  Future<DeletionRequestRecord> createDeletionRequest({
    required String sessionToken,
    required String requestId,
    required String confirmText,
    required String policyVersion,
  }) async {
    final json = await _requestJson(
      method: 'POST',
      path: '/api/v1/account/deletion-requests',
      bearerToken: sessionToken,
      body: <String, Object?>{
        'requestId': requestId,
        'confirmText': confirmText,
        'policyVersion': policyVersion,
      },
      expectedStatuses: const <int>{202},
    );
    final record = DeletionRequestRecord.tryFromJson(json);
    if (record == null) {
      throw const MochiApiError(
        statusCode: 503,
        code: 'SERVICE_UNAVAILABLE',
        message: '注销响应缺少必要状态凭据，请稍后重试。',
      );
    }
    return record;
  }

  @override
  Future<DeletionStatusResponseModel> getDeletionRequestStatus({
    required String deletionRequestId,
    required String statusToken,
  }) async {
    final encodedId = Uri.encodeComponent(deletionRequestId);
    final json = await _requestJson(
      method: 'GET',
      path: '/api/v1/account/deletion-requests/$encodedId',
      bearerToken: statusToken,
      expectedStatuses: const <int>{200},
    );
    return DeletionStatusResponseModel.fromJson(json);
  }

  @override
  Future<AuthSessionResponseModel> registerPassword({
    required String requestId,
    required String username,
    required String password,
    required String acceptedPolicyVersion,
  }) async {
    final json = await _requestJson(
      method: 'POST',
      path: '/api/v1/auth/password/register',
      body: <String, Object?>{
        'requestId': requestId,
        'username': username,
        'password': password,
        'acceptedPolicyVersion': acceptedPolicyVersion,
      },
      expectedStatuses: const <int>{201},
    );
    return AuthSessionResponseModel.fromJson(json);
  }

  @override
  Future<AuthSessionResponseModel> loginPassword({
    required String username,
    required String password,
  }) async {
    final json = await _requestJson(
      method: 'POST',
      path: '/api/v1/auth/password/login',
      body: <String, Object?>{
        'username': username,
        'password': password,
      },
      expectedStatuses: const <int>{200},
    );
    return AuthSessionResponseModel.fromJson(json);
  }

  @override
  Future<bool> changePassword({
    required String sessionToken,
    required String requestId,
    required String currentPassword,
    required String newPassword,
  }) async {
    final json = await _requestJson(
      method: 'POST',
      path: '/api/v1/auth/password/change',
      bearerToken: sessionToken,
      body: <String, Object?>{
        'requestId': requestId,
        'currentPassword': currentPassword,
        'newPassword': newPassword,
      },
      expectedStatuses: const <int>{200},
    );
    return json['ok'] == true;
  }

  @override
  Future<bool> requestEmailBind({
    required String sessionToken,
    required String requestId,
    required String email,
  }) async {
    final json = await _requestJson(
      method: 'POST',
      path: '/api/v1/me/email/bind-request',
      bearerToken: sessionToken,
      body: <String, Object?>{
        'requestId': requestId,
        'email': email,
      },
      expectedStatuses: const <int>{202},
    );
    return json['accepted'] == true;
  }

  @override
  Future<bool> verifyBoundEmail({
    required String verifyToken,
  }) async {
    final json = await _requestJson(
      method: 'POST',
      path: '/api/v1/me/email/verify',
      body: <String, Object?>{'verifyToken': verifyToken},
      expectedStatuses: const <int>{200},
    );
    return json['ok'] == true;
  }

  @override
  Future<bool> requestPasswordReset({
    required String email,
  }) async {
    final json = await _requestJson(
      method: 'POST',
      path: '/api/v1/auth/password/reset/request',
      body: <String, Object?>{'email': email},
      expectedStatuses: const <int>{202},
    );
    return json['accepted'] == true;
  }

  @override
  Future<bool> confirmPasswordReset({
    required String requestId,
    required String resetToken,
    required String newPassword,
  }) async {
    final json = await _requestJson(
      method: 'POST',
      path: '/api/v1/auth/password/reset/confirm',
      body: <String, Object?>{
        'requestId': requestId,
        'resetToken': resetToken,
        'newPassword': newPassword,
      },
      expectedStatuses: const <int>{200},
    );
    return json['ok'] == true;
  }

  @override
  Future<WechatChallengeCreateResult> createWechatChallenge({
    required String requestId,
    required String deviceBindingHash,
  }) async {
    final json = await _requestJson(
      method: 'POST',
      path: '/api/v1/auth/wechat/challenges',
      body: <String, Object?>{
        'requestId': requestId,
        'deviceBindingHash': deviceBindingHash,
      },
      expectedStatuses: const <int>{201},
    );
    return WechatChallengeCreateResult.fromJson(json);
  }

  @override
  Future<WechatChallengeStatusResult> cancelWechatChallenge({
    required String challengeId,
    required String challengeSecret,
    required String deviceBindingHash,
  }) async {
    final encodedId = Uri.encodeComponent(challengeId);
    final json = await _requestJson(
      method: 'POST',
      path: '/api/v1/auth/wechat/challenges/$encodedId/cancel',
      body: <String, Object?>{
        'challengeSecret': challengeSecret,
        'deviceBindingHash': deviceBindingHash,
      },
      expectedStatuses: const <int>{200},
    );
    return WechatChallengeStatusResult.fromJson(json);
  }

  @override
  Future<AuthSessionResponseModel> exchangeWechatChallenge({
    required String challengeId,
    required String challengeSecret,
    required String deviceBindingHash,
    required String acceptedPolicyVersion,
  }) async {
    final json = await _requestJson(
      method: 'POST',
      path: '/api/v1/auth/wechat/exchange',
      body: <String, Object?>{
        'challengeId': challengeId,
        'challengeSecret': challengeSecret,
        'deviceBindingHash': deviceBindingHash,
        'acceptedPolicyVersion': acceptedPolicyVersion,
      },
      expectedStatuses: const <int>{200},
    );
    return AuthSessionResponseModel.fromJson(json);
  }

  @override
  Future<AuthSessionResponseModel> exchangeAppleIdentity({
    required String identityToken,
    required String nonce,
    required String acceptedPolicyVersion,
  }) async {
    final json = await _requestJson(
      method: 'POST',
      path: '/api/v1/auth/apple/exchange',
      body: <String, Object?>{
        'identityToken': identityToken,
        'nonce': nonce,
        'acceptedPolicyVersion': acceptedPolicyVersion,
      },
      expectedStatuses: const <int>{200},
    );
    return AuthSessionResponseModel.fromJson(json);
  }

  @override
  void close() {
    if (_ownsClient) {
      _httpClient.close(force: true);
    }
  }
}
