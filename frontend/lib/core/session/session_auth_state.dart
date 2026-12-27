/// Default Q02 policy version aligned with isolated APP-09 backend config.
const String kDefaultPolicyVersion = 'draft-v0.1-isolated';

/// Default unlocked outfits for every new or guest account (PRD §09, G0).
const List<String> kDefaultUnlockedOutfits = <String>[
  'moon_collar',
  'amber_headband',
  'moon_pillow',
  'cloud_cap',
  'aurora_phones',
];

/// Server-confirmed personal record save consent snapshot (`ConsentSnapshot`).
class ConsentSnapshotModel {
  const ConsentSnapshotModel({
    required this.saveEnabled,
    required this.consentVersion,
    required this.policyVersion,
    required this.updatedAtMs,
  });

  final bool saveEnabled;
  final int consentVersion;
  final String policyVersion;
  final int updatedAtMs;

  factory ConsentSnapshotModel.fromJson(Map<String, dynamic> json) {
    return ConsentSnapshotModel(
      saveEnabled: json['saveEnabled'] == true,
      consentVersion: (json['consentVersion'] as num?)?.toInt() ?? 1,
      policyVersion: (json['policyVersion'] as String?) ?? kDefaultPolicyVersion,
      updatedAtMs: (json['updatedAtMs'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'saveEnabled': saveEnabled,
        'consentVersion': consentVersion,
        'policyVersion': policyVersion,
        'updatedAtMs': updatedAtMs,
      };
}

/// Server-confirmed trophy unlock summary (`TrophyReward`).
class TrophyRewardModel {
  const TrophyRewardModel({
    required this.unlocked,
    this.rewardCode = 'star_trophy',
    this.grantedAtMs,
    this.sourceKind,
    this.sourceRecordId,
  });

  final bool unlocked;
  final String rewardCode;
  final int? grantedAtMs;
  final String? sourceKind;
  final String? sourceRecordId;

  factory TrophyRewardModel.fromJson(Map<String, dynamic> json) {
    return TrophyRewardModel(
      unlocked: json['unlocked'] == true,
      rewardCode: (json['rewardCode'] as String?) ?? 'star_trophy',
      grantedAtMs: (json['grantedAtMs'] as num?)?.toInt(),
      sourceKind: json['sourceKind'] as String?,
      sourceRecordId: json['sourceRecordId'] as String?,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'unlocked': unlocked,
        'rewardCode': rewardCode,
        'grantedAtMs': grantedAtMs,
        'sourceKind': sourceKind,
        'sourceRecordId': sourceRecordId,
      };
}

/// Server-confirmed wardrobe summary (`WardrobeSummary`).
class WardrobeSummaryModel {
  const WardrobeSummaryModel({
    required this.equippedOutfit,
    required this.unlockedOutfits,
    required this.trophy,
  });

  const WardrobeSummaryModel.defaultGuest()
      : equippedOutfit = 'moon_collar',
        unlockedOutfits = kDefaultUnlockedOutfits,
        trophy = const TrophyRewardModel(unlocked: false);

  final String equippedOutfit;
  final List<String> unlockedOutfits;
  final TrophyRewardModel trophy;

  factory WardrobeSummaryModel.fromJson(Map<String, dynamic> json) {
    final rawUnlocked = json['unlockedOutfits'];
    final unlocked = rawUnlocked is List
        ? rawUnlocked.whereType<String>().toList(growable: false)
        : kDefaultUnlockedOutfits;
    final rawTrophy = json['trophy'];
    return WardrobeSummaryModel(
      equippedOutfit: (json['equippedOutfit'] as String?) ?? 'moon_collar',
      unlockedOutfits: unlocked.isEmpty ? kDefaultUnlockedOutfits : unlocked,
      trophy: rawTrophy is Map<String, dynamic>
          ? TrophyRewardModel.fromJson(rawTrophy)
          : const TrophyRewardModel(unlocked: false),
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'equippedOutfit': equippedOutfit,
        'unlockedOutfits': unlockedOutfits,
        'trophy': trophy.toJson(),
      };
}

/// Persisted account deletion tracking state using the scoped single-use
/// `statusToken` returned once by `POST /api/v1/account/deletion-requests` (D6).
class DeletionRequestRecord {
  const DeletionRequestRecord({
    required this.deletionRequestId,
    required this.status,
    required this.requestedAtMs,
    required this.slaDeadlineAtMs,
    required this.statusToken,
    required this.statusTokenExpiresAtMs,
    this.completedAtMs,
  });

  final String deletionRequestId;
  final String status;
  final int requestedAtMs;
  final int slaDeadlineAtMs;
  final int? completedAtMs;
  final String statusToken;
  final int statusTokenExpiresAtMs;

  DeletionRequestRecord copyWithStatus({
    required String status,
    required int requestedAtMs,
    required int slaDeadlineAtMs,
    int? completedAtMs,
  }) {
    return DeletionRequestRecord(
      deletionRequestId: deletionRequestId,
      status: status,
      requestedAtMs: requestedAtMs,
      slaDeadlineAtMs: slaDeadlineAtMs,
      completedAtMs: completedAtMs,
      statusToken: statusToken,
      statusTokenExpiresAtMs: statusTokenExpiresAtMs,
    );
  }

  static DeletionRequestRecord? tryFromJson(Object? raw) {
    if (raw is! Map) {
      return null;
    }
    final id = raw['deletionRequestId'];
    final status = raw['status'];
    final requested = raw['requestedAtMs'];
    final deadline = raw['slaDeadlineAtMs'];
    final token = raw['statusToken'];
    final tokenExpires = raw['statusTokenExpiresAtMs'];
    final completed = raw['completedAtMs'];
    if (id is! String ||
        id.isEmpty ||
        status is! String ||
        requested is! num ||
        deadline is! num ||
        token is! String ||
        token.isEmpty ||
        tokenExpires is! num) {
      return null;
    }
    return DeletionRequestRecord(
      deletionRequestId: id,
      status: status,
      requestedAtMs: requested.toInt(),
      slaDeadlineAtMs: deadline.toInt(),
      completedAtMs: completed is num ? completed.toInt() : null,
      statusToken: token,
      statusTokenExpiresAtMs: tokenExpires.toInt(),
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'deletionRequestId': deletionRequestId,
        'status': status,
        'requestedAtMs': requestedAtMs,
        'slaDeadlineAtMs': slaDeadlineAtMs,
        'completedAtMs': completedAtMs,
        'statusToken': statusToken,
        'statusTokenExpiresAtMs': statusTokenExpiresAtMs,
      };
}

/// Pending device-bound WeChat login challenge saved only until consumed,
/// cancelled, or expired (D4).
class PendingWechatChallenge {
  const PendingWechatChallenge({
    required this.challengeId,
    required this.challengeSecret,
    required this.deviceBindingHash,
    required this.expiresAtMs,
    required this.acceptedPolicyVersion,
  });

  final String challengeId;
  final String challengeSecret;
  final String deviceBindingHash;
  final int expiresAtMs;
  final String acceptedPolicyVersion;

  bool isExpiredAt(int nowMs) => nowMs >= expiresAtMs;

  static PendingWechatChallenge? tryFromJson(Object? raw) {
    if (raw is! Map) {
      return null;
    }
    final id = raw['challengeId'];
    final secret = raw['challengeSecret'];
    final deviceHash = raw['deviceBindingHash'];
    final expiresAt = raw['expiresAtMs'];
    final policy = raw['acceptedPolicyVersion'];
    if (id is! String ||
        id.isEmpty ||
        secret is! String ||
        secret.isEmpty ||
        deviceHash is! String ||
        deviceHash.length != 64 ||
        expiresAt is! num ||
        policy is! String ||
        policy.isEmpty) {
      return null;
    }
    return PendingWechatChallenge(
      challengeId: id,
      challengeSecret: secret,
      deviceBindingHash: deviceHash,
      expiresAtMs: expiresAt.toInt(),
      acceptedPolicyVersion: policy,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'challengeId': challengeId,
        'challengeSecret': challengeSecret,
        'deviceBindingHash': deviceBindingHash,
        'expiresAtMs': expiresAtMs,
        'acceptedPolicyVersion': acceptedPolicyVersion,
      };
}

/// Client-side read-only view of session, save-consent, and wardrobe boundaries.
/// Shared across Home, Sport/Workout, Sleep Audio, Profile, and future APP-12 sync.
class SessionAuthState {
  const SessionAuthState({
    required this.isLoggedIn,
    required this.saveEnabled,
    this.accountId,
    this.accountStatus = 'active',
    this.consentVersion = 1,
    this.policyVersion = kDefaultPolicyVersion,
    this.consentUpdatedAtMs = 0,
    this.wardrobe,
    this.displayAlias,
    this.boundEmailHint,
    this.emailVerified = false,
    this.sessionExpiresAtMs,
  });

  const SessionAuthState.guest()
      : isLoggedIn = false,
        saveEnabled = false,
        accountId = null,
        accountStatus = 'active',
        consentVersion = 1,
        policyVersion = kDefaultPolicyVersion,
        consentUpdatedAtMs = 0,
        wardrobe = null,
        displayAlias = null,
        boundEmailHint = null,
        emailVerified = false,
        sessionExpiresAtMs = null;

  final bool isLoggedIn;
  final bool saveEnabled;
  final String? accountId;
  final String accountStatus;
  final int consentVersion;
  final String policyVersion;
  final int consentUpdatedAtMs;
  final WardrobeSummaryModel? wardrobe;
  final String? displayAlias;
  final String? boundEmailHint;
  final bool emailVerified;
  final int? sessionExpiresAtMs;

  bool get isActiveAccount =>
      isLoggedIn &&
      accountStatus == 'active' &&
      accountId != null &&
      accountId!.isNotEmpty;

  /// Only active logged-in users with `saveEnabled == true` may persist
  /// crash-recovery progress locally or enqueue record sync (PRD §06.3, G0 §2.4).
  bool get canPersistRecovery => isActiveAccount && saveEnabled;

  bool isSessionExpiredAt(int nowMs) {
    final expiry = sessionExpiresAtMs;
    return expiry != null && nowMs >= expiry;
  }

  /// Masks long account IDs for UI display while keeping traceability.
  String get maskedAccountId {
    final raw = accountId;
    if (raw == null || raw.isEmpty) {
      return '游客';
    }
    if (raw.length <= 10) {
      return raw;
    }
    return '${raw.substring(0, 6)}…${raw.substring(raw.length - 4)}';
  }

  String get displayTitle {
    if (!isLoggedIn) {
      return '游客模式';
    }
    final alias = displayAlias?.trim();
    if (alias != null && alias.isNotEmpty) {
      return alias;
    }
    return '已登录账号';
  }

  SessionAuthState copyWith({
    bool? isLoggedIn,
    bool? saveEnabled,
    String? accountId,
    bool clearAccountId = false,
    String? accountStatus,
    int? consentVersion,
    String? policyVersion,
    int? consentUpdatedAtMs,
    WardrobeSummaryModel? wardrobe,
    bool clearWardrobe = false,
    String? displayAlias,
    bool clearDisplayAlias = false,
    String? boundEmailHint,
    bool clearBoundEmailHint = false,
    bool? emailVerified,
    int? sessionExpiresAtMs,
    bool clearSessionExpiresAtMs = false,
  }) {
    return SessionAuthState(
      isLoggedIn: isLoggedIn ?? this.isLoggedIn,
      saveEnabled: saveEnabled ?? this.saveEnabled,
      accountId: clearAccountId ? null : (accountId ?? this.accountId),
      accountStatus: accountStatus ?? this.accountStatus,
      consentVersion: consentVersion ?? this.consentVersion,
      policyVersion: policyVersion ?? this.policyVersion,
      consentUpdatedAtMs: consentUpdatedAtMs ?? this.consentUpdatedAtMs,
      wardrobe: clearWardrobe ? null : (wardrobe ?? this.wardrobe),
      displayAlias:
          clearDisplayAlias ? null : (displayAlias ?? this.displayAlias),
      boundEmailHint:
          clearBoundEmailHint ? null : (boundEmailHint ?? this.boundEmailHint),
      emailVerified: emailVerified ?? this.emailVerified,
      sessionExpiresAtMs: clearSessionExpiresAtMs
          ? null
          : (sessionExpiresAtMs ?? this.sessionExpiresAtMs),
    );
  }
}
