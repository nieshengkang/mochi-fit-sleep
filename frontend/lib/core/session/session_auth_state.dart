/// Client-side read-only view of session and save-consent boundaries.
/// APP-07 defaults strictly to guest mode until APP-09/APP-10 wire real auth.
class SessionAuthState {
  const SessionAuthState({
    required this.isLoggedIn,
    required this.saveEnabled,
    this.accountId,
  });

  const SessionAuthState.guest()
      : isLoggedIn = false,
        saveEnabled = false,
        accountId = null;

  final bool isLoggedIn;
  final bool saveEnabled;
  final String? accountId;

  /// Only logged-in users with save consent enabled may persist crash-recovery
  /// progress locally (PRD §06.3).
  bool get canPersistRecovery =>
      isLoggedIn && saveEnabled && accountId != null && accountId!.isNotEmpty;
}
