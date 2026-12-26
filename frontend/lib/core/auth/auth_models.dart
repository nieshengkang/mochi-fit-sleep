import '../session/session_auth_state.dart';
import '../time/beijing_clock.dart';

/// Custom callback URL scheme confirmed in APP-10 D1.
const String kMochiAuthCallbackScheme = 'mochifitsleep';
const String kMochiWechatCallbackHost = 'auth';
const String kMochiWechatCallbackPath = '/wechat-callback';

/// Compile-time configurable API endpoint and policy version (APP-10 D4).
/// Defaults to empty `apiBaseUrl` so unconfigured builds remain strictly fail-closed.
class MochiApiConfig {
  const MochiApiConfig({
    required this.apiBaseUrl,
    required this.policyVersion,
    this.requestTimeout = const Duration(seconds: 12),
  });

  factory MochiApiConfig.fromEnvironment() {
    const rawBase = String.fromEnvironment('MOCHI_API_BASE_URL', defaultValue: '');
    const rawPolicy = String.fromEnvironment(
      'MOCHI_POLICY_VERSION',
      defaultValue: kDefaultPolicyVersion,
    );
    return MochiApiConfig(
      apiBaseUrl: rawBase.trim(),
      policyVersion: rawPolicy.trim().isEmpty ? kDefaultPolicyVersion : rawPolicy.trim(),
    );
  }

  final String apiBaseUrl;
  final String policyVersion;
  final Duration requestTimeout;

  bool get isConfigured {
    final uri = Uri.tryParse(apiBaseUrl);
    if (uri == null ||
        !uri.hasAuthority ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment ||
        uri.port < 1 ||
        uri.port > 65535) {
      return false;
    }
    // Plain HTTP is for non-release isolated tests only.
    return uri.scheme == 'https' ||
        (uri.scheme == 'http' && !const bool.fromEnvironment('dart.vm.product'));
  }

  Uri resolveApiUri(String apiPath) {
    final normalizedBase = apiBaseUrl.endsWith('/')
        ? apiBaseUrl.substring(0, apiBaseUrl.length - 1)
        : apiBaseUrl;
    final normalizedPath = apiPath.startsWith('/') ? apiPath : '/$apiPath';
    return Uri.parse('$normalizedBase$normalizedPath');
  }
}

/// Typed exception matching OpenAPI `ErrorEnvelope` plus honest client transport errors.
class MochiApiError implements Exception {
  const MochiApiError({
    required this.statusCode,
    required this.code,
    required this.message,
    this.retryable = false,
    this.details = const <String, Object?>{},
  });

  final int statusCode;
  final String code;
  final String message;
  final bool retryable;
  final Map<String, Object?> details;

  bool get isSessionInvalid => statusCode == 401 && code == 'SESSION_INVALID';
  bool get isChannelDisabled => code == 'AUTH_CHANNEL_DISABLED';
  bool get isAccountLocked => code == 'AUTH_ACCOUNT_LOCKED';
  bool get isPolicyMismatch => code == 'POLICY_VERSION_MISMATCH';
  bool get isChallengeInvalid => code == 'CHALLENGE_INVALID';
  bool get isAccountDeleting => code == 'ACCOUNT_DELETING';

  String? get suggestedPolicyVersion {
    final raw = details['currentPolicyVersion'];
    return raw is String && raw.trim().isNotEmpty ? raw.trim() : null;
  }

  int? get lockedUntilMs {
    final raw = details['lockedUntilMs'];
    return raw is num ? raw.toInt() : null;
  }

  /// Human-readable Chinese feedback mapped from the 19 OpenAPI error codes.
  String toUserMessage({AppClock? clock}) {
    switch (code) {
      case 'AUTH_CHANNEL_DISABLED':
        if (message.contains('未配置服务端')) {
          return message;
        }
        return '当前登录或邮件通道暂未开放，请继续使用游客模式或改用其他可用方式。';
      case 'AUTH_INVALID_CREDENTIALS':
        return '账号名或密码不正确，请检查后重试。';
      case 'AUTH_ACCOUNT_LOCKED':
        final until = lockedUntilMs;
        if (until != null && clock != null) {
          final remainMs = until - clock.nowUtc().millisecondsSinceEpoch;
          if (remainMs > 0) {
            final mins = (remainMs / 60000).ceil().clamp(1, 60);
            return '连续输错次数过多，账号已临时锁定，请约 $mins 分钟后再试。';
          }
        }
        return '连续输错次数过多，账号已临时锁定，请稍后再试。';
      case 'USERNAME_TAKEN':
        return '该账号名已被注册，请更换一个账号名。';
      case 'POLICY_VERSION_MISMATCH':
        final latest = suggestedPolicyVersion;
        if (latest != null) {
          return '协议与隐私政策版本已更新（最新：$latest），请重新确认后再提交。';
        }
        return '协议与隐私政策版本已更新，请重新确认后再提交。';
      case 'CHALLENGE_INVALID':
        return '本次微信确认已过期、取消或与当前设备不匹配，请重新发起。';
      case 'TOKEN_INVALID_OR_EXPIRED':
        return '验证码或重置令牌无效、已使用或已过期，请重新获取。';
      case 'SESSION_INVALID':
        return '当前登录状态已失效，已安全退出到游客模式，请重新登录。';
      case 'ACCOUNT_DELETING':
        return '该账号已进入注销处理流程，无法登录或修改数据。';
      case 'VERSION_CONFLICT':
        return '授权或账号状态已被更新，请刷新后重试。';
      case 'IDEMPOTENCY_CONFLICT':
        return '该操作请求与之前提交的内容不一致，请重新操作。';
      case 'CONSENT_DISABLED':
        return '个人记录保存未开启，请在「数据与隐私」开启后再试。';
      case 'VALIDATION_ERROR':
        return _friendlyValidationMessage();
      case 'SERVICE_UNAVAILABLE':
        return '服务暂时不可用，请稍后再试。';
      case 'NETWORK_ERROR':
        return '无法连接到服务器，请检查网络后再试。';
      default:
        return message.isNotEmpty ? message : '操作未能完成，请稍后重试。';
    }
  }

  String _friendlyValidationMessage() {
    final lower = message.toLowerCase();
    if (lower.contains('confirmtext') || lower.contains('delete')) {
      return '请准确输入确认词 DELETE 后再提交注销申请。';
    }
    if (lower.contains('email')) {
      return '请输入有效的邮箱地址。';
    }
    if (lower.contains('password')) {
      return '密码长度需在 8～128 位之间。';
    }
    if (lower.contains('username')) {
      return '账号名需为 3～32 位字母、数字、下划线或短横线。';
    }
    return '输入信息格式不正确，请检查后重试。';
  }

  static MochiApiError fromHttpResponse(int statusCode, Object? decodedBody) {
    if (decodedBody is Map && decodedBody['error'] is Map) {
      final err = decodedBody['error'] as Map;
      final code = (err['code'] as String?) ?? 'UNKNOWN_ERROR';
      final message = (err['message'] as String?) ?? 'Request failed ($statusCode)';
      final retryable = err['retryable'] == true;
      final rawDetails = err['details'];
      final details = <String, Object?>{};
      if (rawDetails is Map) {
        for (final entry in rawDetails.entries) {
          if (entry.key is String) {
            details[entry.key as String] = entry.value;
          }
        }
      }
      return MochiApiError(
        statusCode: statusCode,
        code: code,
        message: message,
        retryable: retryable,
        details: details,
      );
    }
    return MochiApiError(
      statusCode: statusCode,
      code: statusCode == 401
          ? 'SESSION_INVALID'
          : (statusCode == 503 ? 'SERVICE_UNAVAILABLE' : 'UNKNOWN_ERROR'),
      message: '请求失败（HTTP $statusCode）',
      retryable: statusCode >= 500,
    );
  }

  @override
  String toString() => 'MochiApiError($statusCode, $code, $message)';
}

/// Response DTO for `GET /api/v1/me`.
class MeResponseModel {
  const MeResponseModel({
    required this.accountId,
    required this.accountStatus,
    required this.consent,
    required this.wardrobe,
    required this.serverTimeMs,
  });

  final String accountId;
  final String accountStatus;
  final ConsentSnapshotModel consent;
  final WardrobeSummaryModel wardrobe;
  final int serverTimeMs;

  factory MeResponseModel.fromJson(Map<String, dynamic> json) {
    return MeResponseModel(
      accountId: (json['accountId'] as String?) ?? '',
      accountStatus: (json['accountStatus'] as String?) ?? 'active',
      consent: ConsentSnapshotModel.fromJson(
        (json['consent'] as Map<String, dynamic>?) ?? const <String, dynamic>{},
      ),
      wardrobe: WardrobeSummaryModel.fromJson(
        (json['wardrobe'] as Map<String, dynamic>?) ?? const <String, dynamic>{},
      ),
      serverTimeMs: (json['serverTimeMs'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Response DTO for password register/login, WeChat exchange, and Apple exchange.
class AuthSessionResponseModel {
  const AuthSessionResponseModel({
    required this.sessionId,
    required this.sessionToken,
    required this.expiresAtMs,
    required this.accountId,
    required this.accountStatus,
    required this.consent,
    required this.wardrobe,
    required this.isNewAccount,
  });

  final String sessionId;
  final String sessionToken;
  final int expiresAtMs;
  final String accountId;
  final String accountStatus;
  final ConsentSnapshotModel consent;
  final WardrobeSummaryModel wardrobe;
  final bool isNewAccount;

  factory AuthSessionResponseModel.fromJson(Map<String, dynamic> json) {
    return AuthSessionResponseModel(
      sessionId: (json['sessionId'] as String?) ?? '',
      sessionToken: (json['sessionToken'] as String?) ?? '',
      expiresAtMs: (json['expiresAtMs'] as num?)?.toInt() ?? 0,
      accountId: (json['accountId'] as String?) ?? '',
      accountStatus: (json['accountStatus'] as String?) ?? 'active',
      consent: ConsentSnapshotModel.fromJson(
        (json['consent'] as Map<String, dynamic>?) ?? const <String, dynamic>{},
      ),
      wardrobe: WardrobeSummaryModel.fromJson(
        (json['wardrobe'] as Map<String, dynamic>?) ?? const <String, dynamic>{},
      ),
      isNewAccount: json['isNewAccount'] == true,
    );
  }
}

/// Response DTO for `POST /api/v1/auth/wechat/challenges`.
class WechatChallengeCreateResult {
  const WechatChallengeCreateResult({
    required this.challengeId,
    required this.challengeSecret,
    required this.status,
    required this.expiresAtMs,
  });

  final String challengeId;
  final String challengeSecret;
  final String status;
  final int expiresAtMs;

  factory WechatChallengeCreateResult.fromJson(Map<String, dynamic> json) {
    return WechatChallengeCreateResult(
      challengeId: (json['challengeId'] as String?) ?? '',
      challengeSecret: (json['challengeSecret'] as String?) ?? '',
      status: (json['status'] as String?) ?? 'pending',
      expiresAtMs: (json['expiresAtMs'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Response DTO for `POST /api/v1/auth/wechat/challenges/{id}/cancel`.
class WechatChallengeStatusResult {
  const WechatChallengeStatusResult({
    required this.challengeId,
    required this.status,
    required this.expiresAtMs,
  });

  final String challengeId;
  final String status;
  final int expiresAtMs;

  factory WechatChallengeStatusResult.fromJson(Map<String, dynamic> json) {
    return WechatChallengeStatusResult(
      challengeId: (json['challengeId'] as String?) ?? '',
      status: (json['status'] as String?) ?? 'cancelled',
      expiresAtMs: (json['expiresAtMs'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Response DTO for `GET /api/v1/account/deletion-requests/{id}`.
class DeletionStatusResponseModel {
  const DeletionStatusResponseModel({
    required this.deletionRequestId,
    required this.status,
    required this.requestedAtMs,
    required this.slaDeadlineAtMs,
    this.completedAtMs,
  });

  final String deletionRequestId;
  final String status;
  final int requestedAtMs;
  final int slaDeadlineAtMs;
  final int? completedAtMs;

  factory DeletionStatusResponseModel.fromJson(Map<String, dynamic> json) {
    return DeletionStatusResponseModel(
      deletionRequestId: (json['deletionRequestId'] as String?) ?? '',
      status: (json['status'] as String?) ?? 'pending',
      requestedAtMs: (json['requestedAtMs'] as num?)?.toInt() ?? 0,
      slaDeadlineAtMs: (json['slaDeadlineAtMs'] as num?)?.toInt() ?? 0,
      completedAtMs: (json['completedAtMs'] as num?)?.toInt(),
    );
  }
}

/// Parsed deep-link callback payload for `mochifitsleep://auth/wechat-callback`.
/// Strictly ignores any unexpected query parameters such as openId or sessionToken.
class WechatCallbackLink {
  const WechatCallbackLink({
    required this.challengeId,
    required this.isCancel,
    required this.rawUri,
  });

  final String challengeId;
  final bool isCancel;
  final Uri rawUri;

  static WechatCallbackLink? tryParse(Uri uri) {
    if (uri.scheme.toLowerCase() != kMochiAuthCallbackScheme) {
      return null;
    }
    final host = uri.host.toLowerCase();
    final path = uri.path.toLowerCase();
    final matchesHostPath =
        host == kMochiWechatCallbackHost && path == kMochiWechatCallbackPath;
    final matchesLegacySingle = host == 'wechat-callback';
    if (!matchesHostPath && !matchesLegacySingle) {
      return null;
    }
    final challengeId = (uri.queryParameters['challengeId'] ?? '').trim();
    if (challengeId.isEmpty || challengeId.length > 64) {
      return null;
    }
    final action = (uri.queryParameters['action'] ??
            uri.queryParameters['status'] ??
            'confirm')
        .trim()
        .toLowerCase();
    final isCancel = action == 'cancel' || action == 'cancelled';
    if (!isCancel && action != 'confirm' && action != 'confirmed') {
      return null;
    }
    return WechatCallbackLink(
      challengeId: challengeId,
      isCancel: isCancel,
      rawUri: uri,
    );
  }
}
