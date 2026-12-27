import '../sync/records_models.dart';
import 'journal_models.dart';

/// An explicit submission, never inferred from an unsaved draft. The source
/// snapshot is retained separately so revoking a move restores its original day.
class PendingJournalWrite {
  const PendingJournalWrite({
    required this.requestId,
    required this.consentVersion,
    required this.draft,
    required this.source,
    this.toWakeDay,
    this.cancelId,
  });

  final String requestId;
  final int consentVersion;
  final JournalDraft? draft;
  final JournalSummaryModel? source;
  final String? toWakeDay;
  final String? cancelId;

  bool get cancelRequested => cancelId != null;

  PendingJournalWrite withCancellation(String id) => PendingJournalWrite(
    requestId: requestId,
    consentVersion: consentVersion,
    draft: draft,
    source: source,
    cancelId: id,
  );

  String get wakeDay => draft?.wakeDay ?? source!.wakeDay;
  String get displayDay => toWakeDay ?? wakeDay;
  int get expectedVersion => draft?.baseVersion ?? source!.version;
  bool get clearTimes => draft?.clearTimes == true;
  bool get sendTimes =>
      !clearTimes && draft?.timesEdited == true && draft!.hasTimePair;
  bool touches(String day) => day == wakeDay || day == toWakeDay;

  /// Display only. This value must never be used for server edits or deletion.
  JournalSummaryModel get preview {
    final bed = clearTimes
        ? null
        : sendTimes
        ? draft!.bedAtMs
        : source?.bedAtMs;
    final wake = clearTimes
        ? null
        : sendTimes
        ? draft!.wakeAtMs
        : source?.wakeAtMs;
    return JournalSummaryModel(
      journalId: source?.journalId ?? '',
      wakeDay: displayDay,
      mood: draft?.mood.wireValue ?? source!.mood,
      bedAtMs: bed,
      wakeAtMs: wake,
      bedDurationMin: journalBedDurationMinutes(bed, wake),
      version: expectedVersion,
      updatedAtMs: draft?.updatedAtMs ?? source!.updatedAtMs,
    );
  }

  Map<String, Object?> toJson() => {
    'requestId': requestId,
    'consentVersion': consentVersion,
    'draft': draft?.toJson(),
    'source': source?.toJson(),
    'toWakeDay': toWakeDay,
    'cancelId': cancelId,
  };

  static PendingJournalWrite? tryParse(Object? raw) {
    if (raw is! Map<String, dynamic>) return null;
    try {
      final draft = JournalDraft.tryFromJson(raw['draft']);
      final source = raw['source'] == null
          ? null
          : JournalSummaryModel.fromJson(raw['source'] as Map<String, dynamic>);
      final op = PendingJournalWrite(
        requestId: raw['requestId'] as String,
        consentVersion: raw['consentVersion'] as int,
        draft: draft,
        source: source,
        toWakeDay: raw['toWakeDay'] as String?,
        cancelId: raw['cancelId'] as String?,
      );
      // Reject missing or coerced fields instead of replaying a different PUT.
      if (op.requestId.isEmpty ||
          (op.toWakeDay == null ? draft == null : source == null) ||
          (source != null &&
              (source.journalId.isEmpty || source.wakeDay != op.wakeDay)) ||
          (op.toWakeDay == op.wakeDay) ||
          op.expectedVersion < 0 ||
          !_sameFields(raw['draft'], draft?.toJson()) ||
          !_sameFields(raw['source'], source?.toJson()) ||
          !raw.containsKey('toWakeDay') ||
          !raw.containsKey('cancelId') ||
          (op.cancelRequested && (op.cancelId!.isEmpty || op.toWakeDay != null ||
              op.expectedVersion != 0)) ||
          !raw.containsKey('draft') ||
          !raw.containsKey('source') ||
          (draft?.targetJournalId != null && draft!.targetJournalId != source?.journalId)) {
        return null;
      }
      return op;
    } catch (_) {
      return null;
    }
  }

  static bool _sameFields(Object? raw, Map<String, Object?>? fields) =>
      fields == null
      ? raw == null
      : raw is Map &&
            fields.entries.every(
              (e) => raw.containsKey(e.key) && raw[e.key] == e.value,
            );
}
