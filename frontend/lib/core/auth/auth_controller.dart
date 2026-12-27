import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../session/session_auth_state.dart';
import '../time/beijing_clock.dart';
import 'auth_models.dart';
import 'auth_platform_bridge.dart';
import 'auth_secure_store.dart';
import 'mochi_auth_gateway.dart';
import 'mochi_sha256.dart';

/// Describes why the session/auth boundary changed so downstream controllers
/// (`WorkoutController`, `SleepAudioController`, `HomeController`, and future
/// APP-12 sync queues) react cleanly without ever backfilling guest history.
enum AuthTransitionReason {
  restored,
  loggedIn,
  switchedAccount,
  consentUpdated,
  profileRefreshed,
  loggedOut,
  passwordRevoked,
  deletionRequested,
  sessionExpired,
}

class AuthTransitionEvent {
  const AuthTransitionEvent({
    required this.reason,
    required this.previousState,
    required this.nextState,
  });

  final AuthTransitionReason reason;
  final SessionAuthState previousState;
  final SessionAuthState nextState;

  /// Invariant per SSOT §3.4 / G0 §2.5: logging in or enabling consent NEVER
  /// backfills historical guest workout/sleep/journal data.
  bool get shouldBackfillGuestHistory => false;

  bool get requiresAudioAndCacheCleanup =>
      reason == AuthTransitionReason.loggedOut ||
      reason == AuthTransitionReason.switchedAccount ||
      reason == AuthTransitionReason.passwordRevoked ||
      reason == AuthTransitionReason.deletionRequested ||
      reason == AuthTransitionReason.sessionExpired;
}

typedef AuthTransitionHook = Future<void> Function(AuthTransitionEvent event);

/// Outcome returned to UI callers for auth/privacy actions.
class AuthActionOutcome {
  const AuthActionOutcome.success([this.message])
      : ok = true,
        errorCode = null;

  const AuthActionOutcome.failure(this.message, {this.errorCode}) : ok = false;

  final bool ok;
  final String? message;
  final String? errorCode;
}

/// Exact operation metadata required to retry a lost consent response.
class PendingRevocation {
  const PendingRevocation({
    required this.requestId,
    required this.consentVersion,
    required this.policyVersion,
  });

  final String requestId;
  final int consentVersion;
  final String policyVersion;

  Map<String, Object> toJson() => {
    'requestId': requestId,
    'consentVersion': consentVersion,
    'policyVersion': policyVersion,
  };

  static PendingRevocation? tryParse(Object? value) {
    if (value case {
      'requestId': String id,
      'consentVersion': int version,
      'policyVersion': String policy,
    } when id.isNotEmpty && policy.isNotEmpty) {
      return PendingRevocation(
        requestId: id,
        consentVersion: version,
        policyVersion: policy,
      );
    }
    return null;
  }
}

/// Central authentication, consent, WeChat challenge callback, Apple exchange,
/// and deletion-status controller (APP-10, G0 §2.2/§2.4, CCR-20261220-APP-09).
class AuthController extends ChangeNotifier {
  AuthController({
    required this._clock,
    required this._secureStore,
    required MochiAuthGateway gateway,
    required this._platformBridge,
    SessionAuthState initialState = const SessionAuthState.guest(),
    String? initialSessionToken,
    String? policyVersion,
  })  : _gateway = gateway,
        _state = initialState,
        _sessionToken = initialSessionToken,
        _activePolicyVersion =
            (policyVersion != null && policyVersion.trim().isNotEmpty)
                ? policyVersion.trim()
                : gateway.config.policyVersion {
    _linkSub = _platformBridge.incomingAuthLinks.listen((uri) {
      unawaited(handleIncomingAuthUri(uri));
    });
  }

  static const String kSessionTokenKey = 'mochi_auth_session_token_v1';
  static const String kSessionSnapshotKey = 'mochi_auth_session_snapshot_v1';
  static const String kDeviceBindingSeedKey = 'mochi_device_binding_seed_v1';
  static const String kPendingWechatChallengeKey = 'mochi_wechat_challenge_v1';
  static const String kDeletionRecordKey = 'mochi_deletion_record_v1';

  final AppClock _clock;
  final AuthSecureStore _secureStore;
  final MochiAuthGateway _gateway;
  final AuthPlatformBridge _platformBridge;
  final List<AuthTransitionHook> _transitionHooks = <AuthTransitionHook>[];

  StreamSubscription<Uri>? _linkSub;
  SessionAuthState _state;
  String? _sessionToken;
  PendingRevocation? _pendingRevocation;
  String _activePolicyVersion;
  PendingWechatChallenge? _pendingWechatChallenge;
  DeletionRequestRecord? _deletionRecord;
  bool _busy = false;
  bool _disposed = false;
  String? _lastGlobalNotice;
  bool _wechatCallbackInFlight = false;
  Future<void>? _storageHydrationFuture;
  bool _storageHydrated = false;
  final Set<String> _handledWechatChallengeIds = <String>{};

  SessionAuthState get state => _state;
  String? get sessionToken => _sessionToken;
  PendingRevocation? get pendingRevocation => _pendingRevocation;
  String get activePolicyVersion => _activePolicyVersion;
  PendingWechatChallenge? get pendingWechatChallenge => _pendingWechatChallenge;
  DeletionRequestRecord? get deletionRecord => _deletionRecord;
  bool get isBusy => _busy;
  bool get supportsAppleSignInUi => _platformBridge.supportsAppleSignInUi;
  bool get isApiConfigured => _gateway.config.isConfigured;
  String? get lastGlobalNotice => _lastGlobalNotice;

  void addTransitionHook(AuthTransitionHook hook) {
    if (!_transitionHooks.contains(hook)) {
      _transitionHooks.add(hook);
    }
  }

  void removeTransitionHook(AuthTransitionHook hook) {
    _transitionHooks.remove(hook);
  }

  String? takeLastGlobalNotice() {
    final msg = _lastGlobalNotice;
    _lastGlobalNotice = null;
    return msg;
  }

  Future<void> _hydratePersistedState() async {
    await _loadDeletionRecord();
    await _loadPendingWechatChallenge();

    if (!_state.isLoggedIn) {
      final storedToken = await _secureStore.read(kSessionTokenKey);
      final storedSnap = await _secureStore.read(kSessionSnapshotKey);
      if (storedToken != null && storedToken.isNotEmpty && storedSnap != null) {
        final restored = _tryParseSessionSnapshot(storedSnap);
        if (restored != null) {
          final prev = _state;
          _sessionToken = storedToken;
          _state = restored;
          _activePolicyVersion = restored.policyVersion;
          await _dispatchTransition(
            AuthTransitionReason.restored,
            prev,
            _state,
          );
          notifyListeners();
        }
      }
    }
    _storageHydrated = true;
  }

  /// Restores persisted secure session, pending challenge, deletion status,
  /// and processes any initial deep link on cold start without blocking guest UI.
  Future<void> initialize() async {
    await (_storageHydrationFuture ??= _hydratePersistedState());

    final initialUri = await _platformBridge.getInitialAuthLink();
    if (initialUri != null) {
      await handleIncomingAuthUri(initialUri);
    }
  }

  /// Derives a device-stable SHA-256 hex64 binding hash from a persistent
  /// CSPRNG seed saved exclusively in `AuthSecureStore` (D4).
  Future<String> getOrCreateDeviceBindingHash() async {
    var seed = await _secureStore.read(kDeviceBindingSeedKey);
    if (seed == null || seed.trim().length < 24) {
      seed = MochiAuthCrypto.generateOpaqueSecret(length: 48);
      await _secureStore.write(kDeviceBindingSeedKey, seed);
    }
    return MochiAuthCrypto.sha256Hex('mochi-device:$seed');
  }

  bool _currentSession(String token) =>
      !_disposed && _state.isLoggedIn && token == _sessionToken;

  bool _currentConsent(String token, String? accountId, int version) =>
      _currentSession(token) &&
      accountId == _state.accountId &&
      version == _state.consentVersion;

  static const _superseded =
      AuthActionOutcome.failure('登录或授权状态已变更，请刷新后重试。');

  /// Refreshes confirmed identity, consent, and wardrobe snapshot via `GET /api/v1/me`.
  Future<AuthActionOutcome> refreshMe() async {
    final token = _sessionToken;
    if (!_state.isLoggedIn || token == null || token.isEmpty) {
      return const AuthActionOutcome.failure('当前未登录');
    }
    final accountId = _state.accountId;
    final version = _state.consentVersion;
    return _runGuarded(() async {
      late final MeResponseModel me;
      try {
        me = await _gateway.getMe(sessionToken: token);
      } on MochiApiError {
        if (!_currentConsent(token, accountId, version)) return _superseded;
        rethrow;
      }
      // A stale GET must never undo a newer grant or purge its offline queue.
      if (!_currentConsent(token, accountId, version) ||
          me.accountId != accountId ||
          me.consent.consentVersion < version) {
        return _superseded;
      }
      final prev = _state;
      _state = _state.copyWith(
        isLoggedIn: true,
        accountId: me.accountId,
        accountStatus: me.accountStatus,
        saveEnabled: me.consent.saveEnabled,
        consentVersion: me.consent.consentVersion,
        policyVersion: me.consent.policyVersion,
        consentUpdatedAtMs: me.consent.updatedAtMs,
        wardrobe: me.wardrobe,
      );
      _activePolicyVersion = me.consent.policyVersion;
      final next = _state;
      await _persistSessionSnapshot();
      if (!_currentConsent(token, accountId, next.consentVersion)) {
        return _superseded;
      }
      await _dispatchTransition(AuthTransitionReason.profileRefreshed, prev, next);
      return const AuthActionOutcome.success();
    }, sessionToken: token);
  }

  /// Registers a password account (`POST /api/v1/auth/password/register`).
  /// New accounts strictly arrive with `saveEnabled = false` and `consentVersion = 1`.
  Future<AuthActionOutcome> registerWithPassword({
    required String username,
    required String password,
    String? acceptedPolicyVersion,
  }) async {
    final trimmedUser = username.trim();
    if (!RegExp(r'^[A-Za-z0-9_-]{3,32}$').hasMatch(trimmedUser)) {
      return const AuthActionOutcome.failure(
        '账号名需为 3～32 位字母、数字、下划线或短横线。',
        errorCode: 'VALIDATION_ERROR',
      );
    }
    if (password.length < 8 || password.length > 128) {
      return const AuthActionOutcome.failure(
        '密码长度需为 8～128 位。',
        errorCode: 'VALIDATION_ERROR',
      );
    }

    return _runGuarded(() async {
      final reqId = MochiAuthCrypto.generateRequestId(
        'reg',
        timestampMs: _clock.nowUtc().millisecondsSinceEpoch,
      );
      final policy = (acceptedPolicyVersion ?? _activePolicyVersion).trim();
      final res = await _gateway.registerPassword(
        requestId: reqId,
        username: trimmedUser,
        password: password,
        acceptedPolicyVersion: policy,
      );
      await _applyAuthenticatedSession(res, displayAlias: trimmedUser);
      return const AuthActionOutcome.success(
        '注册成功，新账号默认关闭个人记录保存，可在「数据与隐私」按需开启。',
      );
    });
  }

  /// Signs in with username & password (`POST /api/v1/auth/password/login`).
  Future<AuthActionOutcome> loginWithPassword({
    required String username,
    required String password,
  }) async {
    final trimmedUser = username.trim();
    if (trimmedUser.isEmpty || password.isEmpty) {
      return const AuthActionOutcome.failure(
        '请输入账号名和密码。',
        errorCode: 'VALIDATION_ERROR',
      );
    }
    return _runGuarded(() async {
      final res = await _gateway.loginPassword(
        username: trimmedUser,
        password: password,
      );
      await _applyAuthenticatedSession(res, displayAlias: trimmedUser);
      return const AuthActionOutcome.success('登录成功');
    });
  }

  /// Changes password (`POST /api/v1/auth/password/change`); server revokes all
  /// active sessions, so client immediately stops audio and clears local caches.
  Future<AuthActionOutcome> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final token = _sessionToken;
    if (!_state.isLoggedIn || token == null || token.isEmpty) {
      return const AuthActionOutcome.failure('请先登录后再修改密码。');
    }
    if (currentPassword.isEmpty) {
      return const AuthActionOutcome.failure(
        '请输入当前密码。',
        errorCode: 'VALIDATION_ERROR',
      );
    }
    if (newPassword.length < 8 || newPassword.length > 128) {
      return const AuthActionOutcome.failure(
        '新密码长度需为 8～128 位。',
        errorCode: 'VALIDATION_ERROR',
      );
    }
    return _runGuarded(() async {
      final reqId = MochiAuthCrypto.generateRequestId(
        'pwchg',
        timestampMs: _clock.nowUtc().millisecondsSinceEpoch,
      );
      await _gateway.changePassword(
        sessionToken: token,
        requestId: reqId,
        currentPassword: currentPassword,
        newPassword: newPassword,
      );
      if (!_currentSession(token)) return _superseded;
      await _convergeToCleanGuest(
        reason: AuthTransitionReason.passwordRevoked,
        notice: '密码已修改，全部登录会话已失效，请使用新密码重新登录。',
      );
      return const AuthActionOutcome.success('密码已修改，请使用新密码重新登录。');
    }, sessionToken: token);
  }

  /// Requests binding an optional recovery email (`POST /api/v1/me/email/bind-request`).
  Future<AuthActionOutcome> requestEmailBind({required String email}) async {
    final token = _sessionToken;
    if (!_state.isLoggedIn || token == null || token.isEmpty) {
      return const AuthActionOutcome.failure('请先登录后再绑定恢复邮箱。');
    }
    final normalized = email.trim().toLowerCase();
    if (!RegExp(r'^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,63}$')
        .hasMatch(normalized)) {
      return const AuthActionOutcome.failure(
        '请输入有效的邮箱地址。',
        errorCode: 'VALIDATION_ERROR',
      );
    }
    return _runGuarded(() async {
      final reqId = MochiAuthCrypto.generateRequestId(
        'emailbind',
        timestampMs: _clock.nowUtc().millisecondsSinceEpoch,
      );
      await _gateway.requestEmailBind(
        sessionToken: token,
        requestId: reqId,
        email: normalized,
      );
      if (!_currentSession(token)) return _superseded;
      _state = _state.copyWith(
        boundEmailHint: normalized,
        emailVerified: false,
      );
      await _persistSessionSnapshot();
      return const AuthActionOutcome.success('验证邮件已发送，请在邮箱查看一次性验证码后完成验证。');
    }, sessionToken: token);
  }

  /// Verifies a recovery email with its single-use token (`POST /api/v1/me/email/verify`).
  Future<AuthActionOutcome> verifyBoundEmail({required String verifyToken}) async {
    final trimmed = verifyToken.trim();
    if (trimmed.length < 16) {
      return const AuthActionOutcome.failure(
        '请输入完整的邮箱验证令牌（至少 16 位）。',
        errorCode: 'VALIDATION_ERROR',
      );
    }
    final initiatingSession = _sessionToken;
    return _runGuarded(() async {
      await _gateway.verifyBoundEmail(verifyToken: trimmed);
      if (_disposed || initiatingSession != _sessionToken) return _superseded;
      if (_state.isLoggedIn) {
        _state = _state.copyWith(emailVerified: true);
        await _persistSessionSnapshot();
      }
      return const AuthActionOutcome.success('恢复邮箱已完成验证。');
    });
  }

  /// Requests non-enumerating password reset email (`POST /api/v1/auth/password/reset/request`).
  Future<AuthActionOutcome> requestPasswordReset({required String email}) async {
    final normalized = email.trim().toLowerCase();
    if (!RegExp(r'^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,63}$')
        .hasMatch(normalized)) {
      return const AuthActionOutcome.failure(
        '请输入有效的邮箱地址。',
        errorCode: 'VALIDATION_ERROR',
      );
    }
    return _runGuarded(() async {
      await _gateway.requestPasswordReset(email: normalized);
      return const AuthActionOutcome.success(
        '如果该邮箱已绑定且已验证，重置指引已发送，请注意查收。',
      );
    });
  }

  /// Confirms password reset with single-use token (`POST /api/v1/auth/password/reset/confirm`).
  Future<AuthActionOutcome> confirmPasswordReset({
    required String resetToken,
    required String newPassword,
  }) async {
    final trimmedToken = resetToken.trim();
    if (trimmedToken.length < 16) {
      return const AuthActionOutcome.failure(
        '请输入完整的重置令牌（至少 16 位）。',
        errorCode: 'VALIDATION_ERROR',
      );
    }
    if (newPassword.length < 8 || newPassword.length > 128) {
      return const AuthActionOutcome.failure(
        '新密码长度需为 8～128 位。',
        errorCode: 'VALIDATION_ERROR',
      );
    }
    final initiatingSession = _sessionToken;
    return _runGuarded(() async {
      final reqId = MochiAuthCrypto.generateRequestId(
        'pwrst',
        timestampMs: _clock.nowUtc().millisecondsSinceEpoch,
      );
      await _gateway.confirmPasswordReset(
        requestId: reqId,
        resetToken: trimmedToken,
        newPassword: newPassword,
      );
      if (_disposed || initiatingSession != _sessionToken) return _superseded;
      if (_state.isLoggedIn) {
        await _convergeToCleanGuest(
          reason: AuthTransitionReason.passwordRevoked,
          notice: '密码已重置，旧会话已失效，请使用新密码登录。',
        );
      }
      return const AuthActionOutcome.success('密码已重置，请使用新密码重新登录。');
    });
  }

  /// Initiates device-bound one-time WeChat miniapp login challenge (D4).
  Future<AuthActionOutcome> startWechatChallenge({
    String? acceptedPolicyVersion,
  }) async {
    return _runGuarded(() async {
      final deviceHash = await getOrCreateDeviceBindingHash();
      final reqId = MochiAuthCrypto.generateRequestId(
        'wxc',
        timestampMs: _clock.nowUtc().millisecondsSinceEpoch,
      );
      final created = await _gateway.createWechatChallenge(
        requestId: reqId,
        deviceBindingHash: deviceHash,
      );
      final policy = (acceptedPolicyVersion ?? _activePolicyVersion).trim();
      final pending = PendingWechatChallenge(
        challengeId: created.challengeId,
        challengeSecret: created.challengeSecret,
        deviceBindingHash: deviceHash,
        expiresAtMs: created.expiresAtMs,
        acceptedPolicyVersion: policy,
      );
      _pendingWechatChallenge = pending;
      await _secureStore.write(
        kPendingWechatChallengeKey,
        jsonEncode(pending.toJson()),
      );

      final launched = await _platformBridge.openWechatMiniappChallenge(
        challengeId: created.challengeId,
        callbackScheme: kMochiAuthCallbackScheme,
      );
      if (launched) {
        return const AuthActionOutcome.success('已发起微信快捷确认，请在微信完成确认后自动返回。');
      }
      return const AuthActionOutcome.success(
        '已创建一次性登录确认单，等待系统回跳（$kMochiAuthCallbackScheme://auth/wechat-callback）；当前构建未启用真实微信拉起能力。',
      );
    });
  }

  /// Cancels the pending WeChat challenge via backend API and clears local state.
  Future<AuthActionOutcome> cancelPendingWechatChallenge() async {
    if (!_storageHydrated) {
      await (_storageHydrationFuture ??= _hydratePersistedState());
    }

    final pending = _pendingWechatChallenge;
    if (pending == null) {
      return const AuthActionOutcome.success('当前无待确认的微信登录请求。');
    }
    return _runGuarded(() async {
      _handledWechatChallengeIds.add(pending.challengeId);
      try {
        await _gateway.cancelWechatChallenge(
          challengeId: pending.challengeId,
          challengeSecret: pending.challengeSecret,
          deviceBindingHash: pending.deviceBindingHash,
        );
      } finally {
        await _clearPendingWechatChallenge();
      }
      return const AuthActionOutcome.success('已取消本次微信登录确认。');
    });
  }

  /// Handles deep-link callbacks (`mochifitsleep://auth/wechat-callback`).
  /// Strictly guards against expired, mismatched, cancelled, or duplicate callbacks.
  Future<AuthActionOutcome> handleIncomingAuthUri(Uri uri) async {
    final parsed = WechatCallbackLink.tryParse(uri);
    if (parsed == null) {
      return const AuthActionOutcome.failure(
        '无效的登录回跳链接，已忽略。',
        errorCode: 'CHALLENGE_INVALID',
      );
    }

    if (_wechatCallbackInFlight ||
        _handledWechatChallengeIds.contains(parsed.challengeId)) {
      return const AuthActionOutcome.failure(
        '该次微信确认回跳已处理，请勿重复操作。',
        errorCode: 'CHALLENGE_INVALID',
      );
    }

    if (!_storageHydrated) {
      await (_storageHydrationFuture ??= _hydratePersistedState());
    }

    final pending = _pendingWechatChallenge;
    if (pending == null || pending.challengeId != parsed.challengeId) {
      return const AuthActionOutcome.failure(
        '未找到与当前设备匹配的微信确认单，请重新发起登录。',
        errorCode: 'CHALLENGE_INVALID',
      );
    }

    final nowMs = _clock.nowUtc().millisecondsSinceEpoch;
    if (pending.isExpiredAt(nowMs)) {
      _handledWechatChallengeIds.add(pending.challengeId);
      await _clearPendingWechatChallenge();
      _lastGlobalNotice = '本次微信确认已过期，请重新发起登录。';
      notifyListeners();
      return const AuthActionOutcome.failure(
        '本次微信确认已过期，请重新发起登录。',
        errorCode: 'CHALLENGE_INVALID',
      );
    }

    _wechatCallbackInFlight = true;
    _handledWechatChallengeIds.add(pending.challengeId);
    try {
      if (parsed.isCancel) {
        final outcome = await _runGuarded(() async {
          try {
            await _gateway.cancelWechatChallenge(
              challengeId: pending.challengeId,
              challengeSecret: pending.challengeSecret,
              deviceBindingHash: pending.deviceBindingHash,
            );
          } catch (_) {
            // Even if already cancelled on server, always drop local challenge.
          } finally {
            await _clearPendingWechatChallenge();
          }
          _lastGlobalNotice = '已取消微信快捷登录，保持当前状态。';
          return const AuthActionOutcome.failure(
            '已取消微信快捷登录。',
            errorCode: 'CHALLENGE_INVALID',
          );
        });
        return outcome;
      }

      return await _runGuarded(() async {
        try {
          final res = await _gateway.exchangeWechatChallenge(
            challengeId: pending.challengeId,
            challengeSecret: pending.challengeSecret,
            deviceBindingHash: pending.deviceBindingHash,
            acceptedPolicyVersion: pending.acceptedPolicyVersion,
          );
          await _clearPendingWechatChallenge();
          await _applyAuthenticatedSession(res);
          _lastGlobalNotice = '微信快捷登录成功';
          return const AuthActionOutcome.success('微信快捷登录成功');
        } on MochiApiError {
          await _clearPendingWechatChallenge();
          rethrow;
        }
      });
    } finally {
      _wechatCallbackInFlight = false;
    }
  }

  /// Signs in with Apple on iOS via native bridge + `POST /api/v1/auth/apple/exchange`.
  Future<AuthActionOutcome> loginWithApple({
    String? acceptedPolicyVersion,
  }) async {
    if (!_platformBridge.supportsAppleSignInUi) {
      return const AuthActionOutcome.failure(
        '「通过 Apple 登录」仅在 iOS 设备提供。',
        errorCode: 'AUTH_CHANNEL_DISABLED',
      );
    }
    return _runGuarded(() async {
      final nonce = MochiAuthCrypto.generateOpaqueSecret(length: 32);
      final bridgeResult = await _platformBridge.requestAppleSignIn(nonce: nonce);
      if (bridgeResult.status != AppleSignInBridgeStatus.authorized ||
          bridgeResult.identityToken == null) {
        return AuthActionOutcome.failure(
          bridgeResult.message ?? 'Apple 登录未完成，请继续游客体验或改用其他方式。',
          errorCode: bridgeResult.status == AppleSignInBridgeStatus.unavailable
              ? 'AUTH_CHANNEL_DISABLED'
              : 'AUTH_INVALID_CREDENTIALS',
        );
      }
      final policy = (acceptedPolicyVersion ?? _activePolicyVersion).trim();
      final res = await _gateway.exchangeAppleIdentity(
        identityToken: bridgeResult.identityToken!,
        nonce: nonce,
        acceptedPolicyVersion: policy,
      );
      await _applyAuthenticatedSession(res);
      return const AuthActionOutcome.success('Apple 登录成功');
    });
  }

  /// Emergency fallback when the local queue cannot persist its freeze.
  /// Never store health data or a second account identifier in the fallback.
  Future<bool> backUpRevocation(PendingRevocation attempt) async {
    if (_disposed ||
        !_state.canPersistRecovery ||
        attempt.consentVersion != _state.consentVersion) {
      return false;
    }
    _pendingRevocation = attempt;
    try {
      await _persistSessionSnapshot();
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Updates personal record save consent (`PUT /api/v1/me/consent`).
  /// On ANY failure, local confirmed `saveEnabled` is NEVER mutated (A04 / E04).
  Future<AuthActionOutcome> updateSaveConsent({
    required bool saveEnabled,
    String? policyVersion,
    String? requestId,
  }) async {
    final token = _sessionToken;
    if (!_state.isLoggedIn || token == null || token.isEmpty) {
      return const AuthActionOutcome.failure('请先登录后再调整个人记录保存授权。');
    }
    final accountId = _state.accountId;
    final expectedVersion = _state.consentVersion;
    return _runGuarded(() async {
      final reqId = requestId ??
          MochiAuthCrypto.generateRequestId(
            'consent',
            timestampMs: _clock.nowUtc().millisecondsSinceEpoch,
          );
      final targetPolicy = (policyVersion ?? _activePolicyVersion).trim();
      late final ConsentSnapshotModel updated;
      try {
        updated = await _gateway.updateConsent(
          sessionToken: token,
          requestId: reqId,
          saveEnabled: saveEnabled,
          policyVersion: targetPolicy,
          expectedConsentVersion: expectedVersion,
        );
      } on MochiApiError {
        // An expired prior session must never sign out the replacement account.
        if (!_currentConsent(token, accountId, expectedVersion)) {
          return _superseded;
        }
        rethrow;
      }
      if (!_currentConsent(token, accountId, expectedVersion)) {
        return _superseded;
      }
      final prev = _state;
      _state = _state.copyWith(
        saveEnabled: updated.saveEnabled,
        consentVersion: updated.consentVersion,
        policyVersion: updated.policyVersion,
        consentUpdatedAtMs: updated.updatedAtMs,
      );
      _activePolicyVersion = updated.policyVersion;
      final next = _state;
      await _persistSessionSnapshot();
      if (!_currentConsent(token, accountId, updated.consentVersion)) {
        return _superseded;
      }
      await _dispatchTransition(AuthTransitionReason.consentUpdated, prev, next);
      return AuthActionOutcome.success(
        updated.saveEnabled
            ? '已开启个人记录保存（仅作用于之后的新记录，不追传历史游客体验）。'
            : '已关闭个人记录保存，已立即停止本地恢复写入与后续上传。',
      );
    }, sessionToken: token);
  }

  /// Idempotent logout (`POST /api/v1/auth/logout`), stopping audio & clearing
  /// account caches while preserving device-level theme preferences (E06, E10).
  Future<AuthActionOutcome> logout() async {
    final token = _sessionToken;
    if (!_state.isLoggedIn || token == null || token.isEmpty) {
      await _convergeToCleanGuest(reason: AuthTransitionReason.loggedOut);
      return const AuthActionOutcome.success('已回到游客模式。');
    }
    return _runGuarded(() async {
      final reqId = MochiAuthCrypto.generateRequestId(
        'logout',
        timestampMs: _clock.nowUtc().millisecondsSinceEpoch,
      );
      try {
        await _gateway.logout(sessionToken: token, requestId: reqId);
      } on MochiApiError catch (err) {
        if (!err.isSessionInvalid) {
          rethrow;
        }
      }
      if (!_currentSession(token)) return _superseded;
      await _convergeToCleanGuest(
        reason: AuthTransitionReason.loggedOut,
        notice: '已退出登录，已清理本机账号缓存并回到游客模式。',
      );
      return const AuthActionOutcome.success('已退出登录。');
    });
  }

  /// Submits account deletion (`POST /api/v1/account/deletion-requests`).
  /// Immediately purges sessionToken, stops audio, clears account caches, and
  /// stores ONLY the scoped `statusToken` record for deletion tracking (D6, Q02).
  Future<AuthActionOutcome> submitAccountDeletion({
    required String confirmText,
    String? policyVersion,
  }) async {
    final token = _sessionToken;
    if (!_state.isLoggedIn || token == null || token.isEmpty) {
      return const AuthActionOutcome.failure('当前未登录，无需提交注销。');
    }
    if (confirmText.trim() != 'DELETE') {
      return const AuthActionOutcome.failure(
        '请准确输入确认词 DELETE 后再提交注销申请。',
        errorCode: 'VALIDATION_ERROR',
      );
    }
    return _runGuarded(() async {
      final reqId = MochiAuthCrypto.generateRequestId(
        'delreq',
        timestampMs: _clock.nowUtc().millisecondsSinceEpoch,
      );
      final targetPolicy = (policyVersion ?? _activePolicyVersion).trim();
      final record = await _gateway.createDeletionRequest(
        sessionToken: token,
        requestId: reqId,
        confirmText: 'DELETE',
        policyVersion: targetPolicy,
      );
      if (!_currentSession(token)) return _superseded;
      _deletionRecord = record;
      await _secureStore.write(kDeletionRecordKey, jsonEncode(record.toJson()));
      if (!_currentSession(token)) return _superseded;
      await _convergeToCleanGuest(
        reason: AuthTransitionReason.deletionRequested,
        notice: '注销申请已受理，旧会话已全部失效，可使用受限状态凭据查询处理进度。',
      );
      return const AuthActionOutcome.success('注销申请已提交，当前已退出到受限进度查看态。');
    }, sessionToken: token);
  }

  /// Queries account deletion progress using ONLY the scoped `statusToken`.
  Future<AuthActionOutcome> refreshDeletionStatus() async {
    final record = _deletionRecord;
    if (record == null) {
      return const AuthActionOutcome.failure('本机暂无进行中的注销申请单。');
    }
    return _runGuarded(() async {
      try {
        final fresh = await _gateway.getDeletionRequestStatus(
          deletionRequestId: record.deletionRequestId,
          statusToken: record.statusToken,
        );
        _deletionRecord = record.copyWithStatus(
          status: fresh.status,
          requestedAtMs: fresh.requestedAtMs,
          slaDeadlineAtMs: fresh.slaDeadlineAtMs,
          completedAtMs: fresh.completedAtMs,
        );
        await _secureStore.write(
          kDeletionRecordKey,
          jsonEncode(_deletionRecord!.toJson()),
        );
        return const AuthActionOutcome.success('已更新注销处理进度。');
      } on MochiApiError catch (err) {
        if (err.isSessionInvalid) {
          return const AuthActionOutcome.failure(
            '注销状态凭据已过期或注销已完成，可清除本机注销单回到游客模式。',
            errorCode: 'SESSION_INVALID',
          );
        }
        rethrow;
      }
    });
  }

  /// Clears the persisted local deletion ticket and returns to clean guest mode.
  Future<void> clearLocalDeletionRecord() async {
    _deletionRecord = null;
    await _secureStore.delete(kDeletionRecordKey);
    notifyListeners();
  }

  /// Applies a server-confirmed wardrobe snapshot (from equip or trophy unlock)
  /// without mutating consent or login state.
  Future<void> applyWardrobeSnapshot(WardrobeSummaryModel wardrobe) async {
    if (!_state.isLoggedIn) {
      return;
    }
    _state = _state.copyWith(wardrobe: wardrobe);
    await _persistSessionSnapshot();
    if (!_disposed) {
      notifyListeners();
    }
  }

  /// A late 401 applies only to the token that sent the request. The same
  /// account may already have a new session without a change of account ID.
  Future<bool> handleExternalSessionInvalid(String requestToken) async {
    if (!_currentSession(requestToken)) return false;
    await _convergeToCleanGuest(
      reason: AuthTransitionReason.sessionExpired,
      notice: '当前登录状态已失效，已安全回到游客模式，请重新登录。',
    );
    return true;
  }

  Future<void> _applyAuthenticatedSession(
    AuthSessionResponseModel res, {
    String? displayAlias,
  }) async {
    final prev = _state;
    final switchingAccount = prev.isLoggedIn &&
        prev.accountId != null &&
        prev.accountId != res.accountId;

    // If switching from another account, purge previous account's runtime state
    // (stops audio & clears old caches) BEFORE installing the new session.
    if (switchingAccount) {
      await _clearPersistedSessionOnly();
      await _dispatchTransition(
        AuthTransitionReason.switchedAccount,
        prev,
        const SessionAuthState.guest(),
      );
    }

    // Clear any stale local deletion ticket once user explicitly signs in to an active account.
    if (_deletionRecord != null) {
      _deletionRecord = null;
      await _secureStore.delete(kDeletionRecordKey);
    }

    _sessionToken = res.sessionToken;
    _state = SessionAuthState(
      isLoggedIn: true,
      saveEnabled: res.consent.saveEnabled,
      accountId: res.accountId,
      accountStatus: res.accountStatus,
      consentVersion: res.consent.consentVersion,
      policyVersion: res.consent.policyVersion,
      consentUpdatedAtMs: res.consent.updatedAtMs,
      wardrobe: res.wardrobe,
      displayAlias: displayAlias,
      sessionExpiresAtMs: res.expiresAtMs,
    );
    _activePolicyVersion = res.consent.policyVersion;
    await _secureStore.write(kSessionTokenKey, res.sessionToken);
    await _persistSessionSnapshot();

    await _dispatchTransition(
      switchingAccount
          ? AuthTransitionReason.switchedAccount
          : AuthTransitionReason.loggedIn,
      switchingAccount ? const SessionAuthState.guest() : prev,
      _state,
    );
  }

  Future<void> _convergeToCleanGuest({
    required AuthTransitionReason reason,
    String? notice,
  }) async {
    final prev = _state;
    _sessionToken = null;
    _state = const SessionAuthState.guest();
    if (notice != null) {
      _lastGlobalNotice = notice;
    }
    await _clearPersistedSessionOnly();
    await _clearPendingWechatChallenge();
    await _dispatchTransition(reason, prev, _state);
    if (!_disposed) {
      notifyListeners();
    }
  }

  Future<void> _dispatchTransition(
    AuthTransitionReason reason,
    SessionAuthState previous,
    SessionAuthState next,
  ) async {
    final event = AuthTransitionEvent(
      reason: reason,
      previousState: previous,
      nextState: next,
    );
    for (final hook in List<AuthTransitionHook>.from(_transitionHooks)) {
      await hook(event);
    }
  }

  Future<AuthActionOutcome> _runGuarded(
    Future<AuthActionOutcome> Function() action, {
    String? sessionToken,
  }) async {
    if (_disposed) {
      return const AuthActionOutcome.failure('页面已关闭');
    }
    _busy = true;
    notifyListeners();
    try {
      return await action();
    } on MochiApiError catch (err) {
      if (sessionToken != null && !_currentSession(sessionToken)) {
        return _superseded;
      }
      if (err.isPolicyMismatch && err.suggestedPolicyVersion != null) {
        _activePolicyVersion = err.suggestedPolicyVersion!;
      }
      if (sessionToken != null && err.isSessionInvalid) {
        await _convergeToCleanGuest(
          reason: AuthTransitionReason.sessionExpired,
          notice: err.toUserMessage(clock: _clock),
        );
      }
      return AuthActionOutcome.failure(
        err.toUserMessage(clock: _clock),
        errorCode: err.code,
      );
    } catch (_) {
      return const AuthActionOutcome.failure(
        '操作未能完成，请稍后重试。',
        errorCode: 'UNKNOWN_ERROR',
      );
    } finally {
      _busy = false;
      if (!_disposed) {
        notifyListeners();
      }
    }
  }

  Future<void> _persistSessionSnapshot() async {
    if (!_state.saveEnabled) _pendingRevocation = null;
    final payload = <String, Object?>{
      'accountId': _state.accountId,
      if (_pendingRevocation != null)
        'pendingRevocation': _pendingRevocation!.toJson(),
      'accountStatus': _state.accountStatus,
      'saveEnabled': _state.saveEnabled,
      'consentVersion': _state.consentVersion,
      'policyVersion': _state.policyVersion,
      'consentUpdatedAtMs': _state.consentUpdatedAtMs,
      'wardrobe': _state.wardrobe?.toJson(),
      'displayAlias': _state.displayAlias,
      'boundEmailHint': _state.boundEmailHint,
      'emailVerified': _state.emailVerified,
      'sessionExpiresAtMs': _state.sessionExpiresAtMs,
    };
    await _secureStore.write(kSessionSnapshotKey, jsonEncode(payload));
  }

  Future<void> _clearPersistedSessionOnly() async {
    _pendingRevocation = null;
    await _secureStore.delete(kSessionTokenKey);
    await _secureStore.delete(kSessionSnapshotKey);
  }

  Future<void> _clearPendingWechatChallenge() async {
    _pendingWechatChallenge = null;
    await _secureStore.delete(kPendingWechatChallengeKey);
  }

  Future<void> _loadPendingWechatChallenge() async {
    final raw = await _secureStore.read(kPendingWechatChallengeKey);
    if (raw == null || raw.trim().isEmpty) {
      return;
    }
    try {
      final parsed = PendingWechatChallenge.tryFromJson(jsonDecode(raw));
      if (parsed == null ||
          parsed.isExpiredAt(_clock.nowUtc().millisecondsSinceEpoch)) {
        await _secureStore.delete(kPendingWechatChallengeKey);
        return;
      }
      _pendingWechatChallenge = parsed;
    } catch (_) {
      await _secureStore.delete(kPendingWechatChallengeKey);
    }
  }

  Future<void> _loadDeletionRecord() async {
    final raw = await _secureStore.read(kDeletionRecordKey);
    if (raw == null || raw.trim().isEmpty) {
      return;
    }
    try {
      final parsed = DeletionRequestRecord.tryFromJson(jsonDecode(raw));
      if (parsed == null) {
        await _secureStore.delete(kDeletionRecordKey);
        return;
      }
      _deletionRecord = parsed;
    } catch (_) {
      await _secureStore.delete(kDeletionRecordKey);
    }
  }

  SessionAuthState? _tryParseSessionSnapshot(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) {
        return null;
      }
      final accountId = decoded['accountId'];
      if (accountId is! String || accountId.isEmpty) {
        return null;
      }
      final rawWardrobe = decoded['wardrobe'];
      _pendingRevocation = decoded['saveEnabled'] == true
          ? PendingRevocation.tryParse(decoded['pendingRevocation'])
          : null;
      return SessionAuthState(
        isLoggedIn: true,
        saveEnabled: decoded['saveEnabled'] == true,
        accountId: accountId,
        accountStatus: (decoded['accountStatus'] as String?) ?? 'active',
        consentVersion: (decoded['consentVersion'] as num?)?.toInt() ?? 1,
        policyVersion:
            (decoded['policyVersion'] as String?) ?? kDefaultPolicyVersion,
        consentUpdatedAtMs:
            (decoded['consentUpdatedAtMs'] as num?)?.toInt() ?? 0,
        wardrobe: rawWardrobe is Map
            ? WardrobeSummaryModel.fromJson(
                Map<String, dynamic>.from(rawWardrobe),
              )
            : null,
        displayAlias: decoded['displayAlias'] as String?,
        boundEmailHint: decoded['boundEmailHint'] as String?,
        emailVerified: decoded['emailVerified'] == true,
        sessionExpiresAtMs:
            (decoded['sessionExpiresAtMs'] as num?)?.toInt(),
      );
    } catch (_) {
      return null;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _linkSub?.cancel();
    _linkSub = null;
    super.dispose();
  }
}
