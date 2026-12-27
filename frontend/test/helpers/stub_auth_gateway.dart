import 'dart:async';

import 'package:mochi_fit_sleep/core/auth/auth_models.dart';
import 'package:mochi_fit_sleep/core/auth/auth_platform_bridge.dart';
import 'package:mochi_fit_sleep/core/auth/mochi_auth_gateway.dart';
import 'package:mochi_fit_sleep/core/session/session_auth_state.dart';

class StubAuthPlatformBridge implements AuthPlatformBridge {
  StubAuthPlatformBridge({
    this.supportsApple = false,
    this.initialLink,
    this.nextAppleResult = const AppleSignInBridgeResult(
      status: AppleSignInBridgeStatus.unavailable,
      message: '当前测试包尚未配置 Apple 登录资质。',
    ),
    this.wechatLaunchResult = false,
  });

  final bool supportsApple;
  final Uri? initialLink;
  AppleSignInBridgeResult nextAppleResult;
  bool wechatLaunchResult;

  final StreamController<Uri> _linkController = StreamController<Uri>.broadcast();
  final List<String> appleRequestedNonces = <String>[];
  final List<String> launchedWechatChallengeIds = <String>[];

  void emitIncomingLink(Uri uri) {
    if (!_linkController.isClosed) {
      _linkController.add(uri);
    }
  }

  @override
  Stream<Uri> get incomingAuthLinks => _linkController.stream;

  @override
  Future<Uri?> getInitialAuthLink() async => initialLink;

  @override
  bool get supportsAppleSignInUi => supportsApple;

  @override
  Future<AppleSignInBridgeResult> requestAppleSignIn({
    required String nonce,
  }) async {
    appleRequestedNonces.add(nonce);
    return nextAppleResult;
  }

  @override
  Future<bool> openWechatMiniappChallenge({
    required String challengeId,
    required String callbackScheme,
  }) async {
    launchedWechatChallengeIds.add(challengeId);
    return wechatLaunchResult;
  }

  @override
  Future<void> dispose() async {
    await _linkController.close();
  }
}

class _StubAccount {
  _StubAccount({
    required this.accountId,
    this.username,
    this.password,
    this.saveEnabled = false,
    this.consentVersion = 1,
    this.policyVersion = kDefaultPolicyVersion,
  });

  final String accountId;
  String? username;
  String? password;
  bool saveEnabled;
  int consentVersion;
  String policyVersion;
  String status = 'active';
  String? verifiedEmail;
  int failedAttempts = 0;
  int? lockedUntilMs;
}

class _StubWechatChallenge {
  _StubWechatChallenge({
    required this.challengeId,
    required this.challengeSecret,
    required this.deviceBindingHash,
    required this.expiresAtMs,
  });

  final String challengeId;
  final String challengeSecret;
  final String deviceBindingHash;
  final int expiresAtMs;
  String status = 'pending';
  String? confirmedOpenId;
}

class _StubDeletion {
  _StubDeletion({
    required this.deletionRequestId,
    required this.accountId,
    required this.statusToken,
    required this.requestedAtMs,
    required this.slaDeadlineAtMs,
    required this.statusTokenExpiresAtMs,
  });

  final String deletionRequestId;
  final String accountId;
  final String statusToken;
  final int requestedAtMs;
  final int slaDeadlineAtMs;
  final int statusTokenExpiresAtMs;
  String status = 'pending';
  int? completedAtMs;
}

/// Deterministic in-memory gateway mirroring APP-09 backend rules & error codes.
class StubMochiAuthGateway implements MochiAuthGateway {
  StubMochiAuthGateway({
    this.nowMsProvider,
    this.passwordEnabled = true,
    this.emailEnabled = true,
    this.wechatEnabled = true,
    this.appleEnabled = true,
    this.currentPolicyVersion = kDefaultPolicyVersion,
  });

  int Function()? nowMsProvider;
  bool passwordEnabled;
  bool emailEnabled;
  bool wechatEnabled;
  bool appleEnabled;
  String currentPolicyVersion;
  Completer<void>? accountWriteGate;
  MochiApiError? nextConsentError;
  MochiApiError? nextMeError;

  final Map<String, _StubAccount> _accounts = <String, _StubAccount>{};
  final Map<String, String> _sessions = <String, String>{}; // token -> accountId
  final Map<String, String> _emailVerifyTokens = <String, String>{}; // token -> accountId:email
  final Map<String, String> _resetTokens = <String, String>{}; // token -> accountId
  final Map<String, _StubWechatChallenge> _challenges = <String, _StubWechatChallenge>{};
  final Map<String, _StubDeletion> _deletions = <String, _StubDeletion>{};

  final List<String> logoutRequestIds = <String>[];
  final List<String> consentRequestIds = <String>[];
  final List<String> queriedDeletionBearerTokens = <String>[];
  int wechatExchangeCallCount = 0;
  int wechatCancelCallCount = 0;

  String? lastIssuedEmailVerifyToken;
  String? lastIssuedPasswordResetToken;
  int _seq = 0;

  int _nowMs() =>
      nowMsProvider?.call() ?? DateTime.utc(2026, 12, 21, 2, 0).millisecondsSinceEpoch;

  @override
  MochiApiConfig get config => MochiApiConfig(
        apiBaseUrl: 'http://127.0.0.1:8000',
        policyVersion: currentPolicyVersion,
      );

  /// Seeds an account directly for test scenarios.
  String seedPasswordAccount({
    required String username,
    required String password,
    bool saveEnabled = false,
    String? verifiedEmail,
  }) {
    _seq += 1;
    final id = 'acc_seed_$_seq';
    final acc = _StubAccount(
      accountId: id,
      username: username.toLowerCase(),
      password: password,
      saveEnabled: saveEnabled,
      policyVersion: currentPolicyVersion,
    )..verifiedEmail = verifiedEmail?.toLowerCase();
    _accounts[id] = acc;
    return id;
  }

  /// Marks a created WeChat challenge as confirmed by [openId] (simulating miniapp).
  void confirmWechatChallengeServerSide(String challengeId, String openId) {
    final ch = _challenges[challengeId];
    if (ch != null && ch.status == 'pending') {
      ch.status = 'confirmed';
      ch.confirmedOpenId = openId;
    }
  }

  /// Updates server-side deletion status for progress polling tests.
  void setDeletionStatus(String deletionRequestId, String status, {int? completedAtMs}) {
    final del = _deletions[deletionRequestId];
    if (del != null) {
      del.status = status;
      del.completedAtMs = completedAtMs;
    }
  }

  void revokeAllSessionsForTest() {
    _sessions.clear();
  }

  _StubAccount _requireSession(String token) {
    final accountId = _sessions[token];
    if (accountId == null) {
      throw const MochiApiError(
        statusCode: 401,
        code: 'SESSION_INVALID',
        message: 'Session token is invalid.',
      );
    }
    final acc = _accounts[accountId];
    if (acc == null) {
      throw const MochiApiError(
        statusCode: 401,
        code: 'SESSION_INVALID',
        message: 'Account not found.',
      );
    }
    return acc;
  }

  AuthSessionResponseModel _issueSession(_StubAccount acc, {required bool isNew}) {
    _seq += 1;
    final token = 'tok_${acc.accountId}_$_seq';
    _sessions[token] = acc.accountId;
    return AuthSessionResponseModel(
      sessionId: 'ses_$_seq',
      sessionToken: token,
      expiresAtMs: _nowMs() + 7 * 24 * 3600 * 1000,
      accountId: acc.accountId,
      accountStatus: acc.status,
      consent: ConsentSnapshotModel(
        saveEnabled: acc.saveEnabled,
        consentVersion: acc.consentVersion,
        policyVersion: acc.policyVersion,
        updatedAtMs: _nowMs(),
      ),
      wardrobe: const WardrobeSummaryModel.defaultGuest(),
      isNewAccount: isNew,
    );
  }

  void _requirePolicy(String version) {
    if (version.trim() != currentPolicyVersion) {
      throw MochiApiError(
        statusCode: 409,
        code: 'POLICY_VERSION_MISMATCH',
        message: 'Policy version mismatch.',
        details: <String, Object?>{'currentPolicyVersion': currentPolicyVersion},
      );
    }
  }

  @override
  Future<MeResponseModel> getMe({required String sessionToken}) async {
    if (nextMeError != null) {
      final err = nextMeError!;
      nextMeError = null;
      throw err;
    }
    final acc = _requireSession(sessionToken);
    return MeResponseModel(
      accountId: acc.accountId,
      accountStatus: acc.status,
      consent: ConsentSnapshotModel(
        saveEnabled: acc.saveEnabled,
        consentVersion: acc.consentVersion,
        policyVersion: acc.policyVersion,
        updatedAtMs: _nowMs(),
      ),
      wardrobe: const WardrobeSummaryModel.defaultGuest(),
      serverTimeMs: _nowMs(),
    );
  }

  @override
  Future<bool> logout({
    required String sessionToken,
    required String requestId,
  }) async {
    if (accountWriteGate != null) await accountWriteGate!.future;
    logoutRequestIds.add(requestId);
    _requireSession(sessionToken);
    _sessions.remove(sessionToken);
    return true;
  }

  @override
  Future<ConsentSnapshotModel> updateConsent({
    required String sessionToken,
    required String requestId,
    required bool saveEnabled,
    required String policyVersion,
    int? expectedConsentVersion,
  }) async {
    consentRequestIds.add(requestId);
    if (nextConsentError != null) {
      final err = nextConsentError!;
      nextConsentError = null;
      throw err;
    }
    _requirePolicy(policyVersion);
    final acc = _requireSession(sessionToken);
    if (acc.status != 'active') {
      throw const MochiApiError(
        statusCode: 409,
        code: 'ACCOUNT_DELETING',
        message: 'Account is deleting.',
      );
    }
    if (expectedConsentVersion != null &&
        expectedConsentVersion != acc.consentVersion) {
      throw const MochiApiError(
        statusCode: 409,
        code: 'VERSION_CONFLICT',
        message: 'Consent version conflict.',
      );
    }
    acc.saveEnabled = saveEnabled;
    acc.consentVersion += 1;
    acc.policyVersion = policyVersion;
    return ConsentSnapshotModel(
      saveEnabled: acc.saveEnabled,
      consentVersion: acc.consentVersion,
      policyVersion: acc.policyVersion,
      updatedAtMs: _nowMs(),
    );
  }

  @override
  Future<DeletionRequestRecord> createDeletionRequest({
    required String sessionToken,
    required String requestId,
    required String confirmText,
    required String policyVersion,
  }) async {
    if (accountWriteGate != null) await accountWriteGate!.future;
    _requirePolicy(policyVersion);
    if (confirmText.trim() != 'DELETE') {
      throw const MochiApiError(
        statusCode: 400,
        code: 'VALIDATION_ERROR',
        message: 'confirmText must equal DELETE',
      );
    }
    final acc = _requireSession(sessionToken);
    if (acc.status != 'active') {
      throw const MochiApiError(
        statusCode: 409,
        code: 'ACCOUNT_DELETING',
        message: 'Already deleting.',
      );
    }
    acc.status = 'deleting';
    _sessions.removeWhere((_, id) => id == acc.accountId);
    _seq += 1;
    final now = _nowMs();
    final delId = 'del_$_seq';
    final statusToken = 'delstat_secret_token_$_seq';
    final sla = now + 21 * 24 * 3600 * 1000;
    final exp = now + 30 * 24 * 3600 * 1000;
    _deletions[delId] = _StubDeletion(
      deletionRequestId: delId,
      accountId: acc.accountId,
      statusToken: statusToken,
      requestedAtMs: now,
      slaDeadlineAtMs: sla,
      statusTokenExpiresAtMs: exp,
    );
    return DeletionRequestRecord(
      deletionRequestId: delId,
      status: 'pending',
      requestedAtMs: now,
      slaDeadlineAtMs: sla,
      statusToken: statusToken,
      statusTokenExpiresAtMs: exp,
    );
  }

  @override
  Future<DeletionStatusResponseModel> getDeletionRequestStatus({
    required String deletionRequestId,
    required String statusToken,
  }) async {
    queriedDeletionBearerTokens.add(statusToken);
    final del = _deletions[deletionRequestId];
    if (del == null ||
        del.statusToken != statusToken ||
        del.statusTokenExpiresAtMs <= _nowMs() ||
        del.status == 'completed') {
      throw const MochiApiError(
        statusCode: 401,
        code: 'SESSION_INVALID',
        message: 'Deletion status token is invalid or expired.',
      );
    }
    return DeletionStatusResponseModel(
      deletionRequestId: del.deletionRequestId,
      status: del.status,
      requestedAtMs: del.requestedAtMs,
      slaDeadlineAtMs: del.slaDeadlineAtMs,
      completedAtMs: del.completedAtMs,
    );
  }

  @override
  Future<AuthSessionResponseModel> registerPassword({
    required String requestId,
    required String username,
    required String password,
    required String acceptedPolicyVersion,
  }) async {
    if (!passwordEnabled) {
      throw const MochiApiError(
        statusCode: 503,
        code: 'AUTH_CHANNEL_DISABLED',
        message: 'Password auth channel is disabled.',
      );
    }
    _requirePolicy(acceptedPolicyVersion);
    final norm = username.trim().toLowerCase();
    for (final acc in _accounts.values) {
      if (acc.username == norm) {
        throw const MochiApiError(
          statusCode: 409,
          code: 'USERNAME_TAKEN',
          message: 'Username is already registered.',
        );
      }
    }
    _seq += 1;
    final acc = _StubAccount(
      accountId: 'acc_pw_$_seq',
      username: norm,
      password: password,
      saveEnabled: false,
      consentVersion: 1,
      policyVersion: acceptedPolicyVersion,
    );
    _accounts[acc.accountId] = acc;
    return _issueSession(acc, isNew: true);
  }

  @override
  Future<AuthSessionResponseModel> loginPassword({
    required String username,
    required String password,
  }) async {
    if (!passwordEnabled) {
      throw const MochiApiError(
        statusCode: 503,
        code: 'AUTH_CHANNEL_DISABLED',
        message: 'Password auth channel is disabled.',
      );
    }
    final norm = username.trim().toLowerCase();
    _StubAccount? found;
    for (final acc in _accounts.values) {
      if (acc.username == norm) {
        found = acc;
        break;
      }
    }
    if (found == null) {
      throw const MochiApiError(
        statusCode: 401,
        code: 'AUTH_INVALID_CREDENTIALS',
        message: 'Invalid username or password.',
      );
    }
    final now = _nowMs();
    if (found.lockedUntilMs != null && found.lockedUntilMs! > now) {
      throw MochiApiError(
        statusCode: 429,
        code: 'AUTH_ACCOUNT_LOCKED',
        message: 'Account temporarily locked.',
        retryable: true,
        details: <String, Object?>{'lockedUntilMs': found.lockedUntilMs},
      );
    }
    if (found.password != password) {
      found.failedAttempts += 1;
      if (found.failedAttempts >= 5) {
        found.lockedUntilMs = now + 15 * 60 * 1000;
        found.failedAttempts = 0;
        throw MochiApiError(
          statusCode: 429,
          code: 'AUTH_ACCOUNT_LOCKED',
          message: 'Account temporarily locked.',
          retryable: true,
          details: <String, Object?>{'lockedUntilMs': found.lockedUntilMs},
        );
      }
      throw const MochiApiError(
        statusCode: 401,
        code: 'AUTH_INVALID_CREDENTIALS',
        message: 'Invalid username or password.',
      );
    }
    if (found.status != 'active') {
      throw const MochiApiError(
        statusCode: 409,
        code: 'ACCOUNT_DELETING',
        message: 'Account is deleting.',
      );
    }
    found.failedAttempts = 0;
    found.lockedUntilMs = null;
    return _issueSession(found, isNew: false);
  }

  @override
  Future<bool> changePassword({
    required String sessionToken,
    required String requestId,
    required String currentPassword,
    required String newPassword,
  }) async {
    if (accountWriteGate != null) await accountWriteGate!.future;
    if (!passwordEnabled) {
      throw const MochiApiError(
        statusCode: 503,
        code: 'AUTH_CHANNEL_DISABLED',
        message: 'Password auth channel is disabled.',
      );
    }
    final acc = _requireSession(sessionToken);
    if (acc.password != currentPassword) {
      throw const MochiApiError(
        statusCode: 401,
        code: 'AUTH_INVALID_CREDENTIALS',
        message: 'Current password is incorrect.',
      );
    }
    acc.password = newPassword;
    _sessions.removeWhere((_, id) => id == acc.accountId);
    return true;
  }

  @override
  Future<bool> requestEmailBind({
    required String sessionToken,
    required String requestId,
    required String email,
  }) async {
    if (accountWriteGate != null) await accountWriteGate!.future;
    if (!passwordEnabled || !emailEnabled) {
      throw const MochiApiError(
        statusCode: 503,
        code: 'AUTH_CHANNEL_DISABLED',
        message: 'Email delivery channel is disabled.',
      );
    }
    final acc = _requireSession(sessionToken);
    _seq += 1;
    final token = 'email_verify_token_00000$_seq';
    _emailVerifyTokens[token] = '${acc.accountId}:${email.trim().toLowerCase()}';
    lastIssuedEmailVerifyToken = token;
    return true;
  }

  @override
  Future<bool> verifyBoundEmail({required String verifyToken}) async {
    if (accountWriteGate != null) await accountWriteGate!.future;
    if (!passwordEnabled) {
      throw const MochiApiError(
        statusCode: 503,
        code: 'AUTH_CHANNEL_DISABLED',
        message: 'Password auth channel is disabled.',
      );
    }
    final entry = _emailVerifyTokens.remove(verifyToken);
    if (entry == null) {
      throw const MochiApiError(
        statusCode: 400,
        code: 'TOKEN_INVALID_OR_EXPIRED',
        message: 'Verification token invalid or expired.',
      );
    }
    final parts = entry.split(':');
    final acc = _accounts[parts[0]];
    if (acc != null) {
      acc.verifiedEmail = parts[1];
    }
    return true;
  }

  @override
  Future<bool> requestPasswordReset({required String email}) async {
    if (!passwordEnabled || !emailEnabled) {
      throw const MochiApiError(
        statusCode: 503,
        code: 'AUTH_CHANNEL_DISABLED',
        message: 'Email delivery channel is disabled.',
      );
    }
    final norm = email.trim().toLowerCase();
    for (final acc in _accounts.values) {
      if (acc.verifiedEmail == norm && acc.status == 'active') {
        _seq += 1;
        final token = 'pwd_reset_token_00000$_seq';
        _resetTokens[token] = acc.accountId;
        lastIssuedPasswordResetToken = token;
        break;
      }
    }
    return true;
  }

  @override
  Future<bool> confirmPasswordReset({
    required String requestId,
    required String resetToken,
    required String newPassword,
  }) async {
    if (accountWriteGate != null) await accountWriteGate!.future;
    if (!passwordEnabled) {
      throw const MochiApiError(
        statusCode: 503,
        code: 'AUTH_CHANNEL_DISABLED',
        message: 'Password auth channel is disabled.',
      );
    }
    final accId = _resetTokens.remove(resetToken);
    if (accId == null) {
      throw const MochiApiError(
        statusCode: 400,
        code: 'TOKEN_INVALID_OR_EXPIRED',
        message: 'Reset token invalid or expired.',
      );
    }
    final acc = _accounts[accId]!;
    acc.password = newPassword;
    _sessions.removeWhere((_, id) => id == acc.accountId);
    return true;
  }

  @override
  Future<WechatChallengeCreateResult> createWechatChallenge({
    required String requestId,
    required String deviceBindingHash,
  }) async {
    if (!wechatEnabled) {
      throw const MochiApiError(
        statusCode: 503,
        code: 'AUTH_CHANNEL_DISABLED',
        message: 'WeChat auth channel is disabled.',
      );
    }
    _seq += 1;
    final id = 'wxc_$_seq';
    final secret = 'wxc_secret_opaque_00000$_seq';
    final expiresAtMs = _nowMs() + 180 * 1000;
    _challenges[id] = _StubWechatChallenge(
      challengeId: id,
      challengeSecret: secret,
      deviceBindingHash: deviceBindingHash.toLowerCase(),
      expiresAtMs: expiresAtMs,
    );
    return WechatChallengeCreateResult(
      challengeId: id,
      challengeSecret: secret,
      status: 'pending',
      expiresAtMs: expiresAtMs,
    );
  }

  @override
  Future<WechatChallengeStatusResult> cancelWechatChallenge({
    required String challengeId,
    required String challengeSecret,
    required String deviceBindingHash,
  }) async {
    wechatCancelCallCount += 1;
    if (!wechatEnabled) {
      throw const MochiApiError(
        statusCode: 503,
        code: 'AUTH_CHANNEL_DISABLED',
        message: 'WeChat auth channel is disabled.',
      );
    }
    final ch = _challenges[challengeId];
    if (ch == null ||
        ch.challengeSecret != challengeSecret ||
        ch.deviceBindingHash != deviceBindingHash.toLowerCase() ||
        (ch.status != 'pending' && ch.status != 'confirmed')) {
      throw const MochiApiError(
        statusCode: 409,
        code: 'CHALLENGE_INVALID',
        message: 'Challenge cannot be cancelled.',
      );
    }
    ch.status = 'cancelled';
    return WechatChallengeStatusResult(
      challengeId: ch.challengeId,
      status: 'cancelled',
      expiresAtMs: ch.expiresAtMs,
    );
  }

  @override
  Future<AuthSessionResponseModel> exchangeWechatChallenge({
    required String challengeId,
    required String challengeSecret,
    required String deviceBindingHash,
    required String acceptedPolicyVersion,
  }) async {
    wechatExchangeCallCount += 1;
    if (!wechatEnabled) {
      throw const MochiApiError(
        statusCode: 503,
        code: 'AUTH_CHANNEL_DISABLED',
        message: 'WeChat auth channel is disabled.',
      );
    }
    _requirePolicy(acceptedPolicyVersion);
    final ch = _challenges[challengeId];
    if (ch == null ||
        ch.challengeSecret != challengeSecret ||
        ch.deviceBindingHash != deviceBindingHash.toLowerCase() ||
        ch.expiresAtMs <= _nowMs() ||
        ch.status != 'confirmed' ||
        ch.confirmedOpenId == null) {
      throw const MochiApiError(
        statusCode: 409,
        code: 'CHALLENGE_INVALID',
        message: 'Challenge invalid.',
      );
    }
    ch.status = 'consumed';
    final accountId = 'acc_wx_${ch.confirmedOpenId}';
    final existing = _accounts[accountId];
    if (existing != null) {
      return _issueSession(existing, isNew: false);
    }
    final created = _StubAccount(
      accountId: accountId,
      saveEnabled: false,
      consentVersion: 1,
      policyVersion: acceptedPolicyVersion,
    );
    _accounts[accountId] = created;
    return _issueSession(created, isNew: true);
  }

  @override
  Future<AuthSessionResponseModel> exchangeAppleIdentity({
    required String identityToken,
    required String nonce,
    required String acceptedPolicyVersion,
  }) async {
    if (!appleEnabled) {
      throw const MochiApiError(
        statusCode: 503,
        code: 'AUTH_CHANNEL_DISABLED',
        message: 'Apple auth channel is disabled.',
      );
    }
    _requirePolicy(acceptedPolicyVersion);
    if (identityToken.length < 16 || nonce.length < 16) {
      throw const MochiApiError(
        statusCode: 401,
        code: 'AUTH_INVALID_CREDENTIALS',
        message: 'Invalid Apple identity token.',
      );
    }
    final accountId = 'acc_apple_${identityToken.substring(0, 8)}';
    final existing = _accounts[accountId];
    if (existing != null) {
      return _issueSession(existing, isNew: false);
    }
    final created = _StubAccount(
      accountId: accountId,
      saveEnabled: false,
      consentVersion: 1,
      policyVersion: acceptedPolicyVersion,
    );
    _accounts[accountId] = created;
    return _issueSession(created, isNew: true);
  }

  @override
  void close() {}
}
