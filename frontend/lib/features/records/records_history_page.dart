import 'package:material_ui/material_ui.dart';

import '../../core/auth/auth_controller.dart';
import '../../core/journal/journal_controller.dart';
import '../../core/journal/journal_models.dart';
import '../../core/journal/pending_journal_write.dart';
import '../../core/sync/records_models.dart';
import '../../core/sync/records_sync_controller.dart';
import '../../core/theme/mochi_theme.dart';
import '../../core/theme/theme_controller.dart';
import '../../core/time/beijing_clock.dart';
import '../../core/widgets/mochi_asset_image.dart';
import '../../core/widgets/mochi_icons.dart';
import '../../core/widgets/mochi_surfaces.dart';
import '../theme/theme_mode_sheet.dart';

/// 05 -> My Records screen (APP-12, D1/D3/D4, E03-E06):
/// - Dedicated pending-sync queue section (strictly separate from confirmed items)
/// - E04 frozen revocation banner allowing ONLY retry revocation
/// - Confirmed cursor-paginated Workouts, Sleep Sessions, and Journals
/// - Single-record tombstone deletion (allowed even when `saveEnabled == false` and >7d)
class RecordsHistoryPage extends StatefulWidget {
  const RecordsHistoryPage({
    super.key,
    required this.authController,
    required this.syncController,
    this.journalController,
    required this.themeController,
    required this.onBack,
    required this.onOpenLogin,
    this.onOpenJournal,
    this.initialCategory = RecordHistoryCategory.workouts,
  });

  final AuthController authController;
  final RecordsSyncController syncController;
  final JournalController? journalController;
  final ThemeController themeController;
  final VoidCallback onBack;
  final VoidCallback onOpenLogin;
  final ValueChanged<JournalSummaryModel>? onOpenJournal;
  final RecordHistoryCategory initialCategory;

  @override
  State<RecordsHistoryPage> createState() => _RecordsHistoryPageState();
}

class _RecordsHistoryPageState extends State<RecordsHistoryPage> {
  late RecordHistoryCategory _category;
  String? _bannerMessage;
  bool _bannerIsError = false;

  @override
  void initState() {
    super.initState();
    _category = widget.initialCategory;
    if (widget.authController.state.isLoggedIn) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        widget.syncController.loadHistory(_category, reset: true);
      });
    }
  }

  void _selectCategory(RecordHistoryCategory next) {
    if (_category == next) return;
    setState(() {
      _category = next;
      _bannerMessage = null;
    });
    if (widget.authController.state.isLoggedIn) {
      widget.syncController.loadHistory(next, reset: true);
    }
  }

  void _setBanner(String message, {bool isError = false}) {
    if (!mounted) return;
    setState(() {
      _bannerMessage = message;
      _bannerIsError = isError;
    });
  }

  Future<void> _retryPending() async {
    final sync = widget.syncController;
    final journals = widget.journalController;
    final hadJournals = (journals?.pendingCount ?? 0) > 0;
    final account = widget.authController.state.accountId;
    bool stale() => !mounted ||
        widget.authController.state.accountId != account ||
        !widget.authController.state.saveEnabled ||
        sync.revocationFrozen;

    await sync.flushPendingQueue();
    if (stale()) return;
    await journals?.flushPendingQueue();
    if (stale()) return;
    if (sync.hasPendingRecords || (journals?.pendingCount ?? 0) > 0) {
      _setBanner('仍有部分记录待同步，请检查网络或单条提示。', isError: true);
    } else {
      // A replay can leave the queue due to a conflict or expired date.
      _setBanner(hadJournals
          ? '同步已结束，请在晨记页核对最新记录。'
          : '同步已结束，请核对最新记录。');
    }
  }

  Future<void> _confirmRetryRevoke() async {
    final outcome = await widget.syncController.revokeSaveConsentWithFreeze();
    _setBanner(
      outcome.message ?? (outcome.ok ? '已关闭个人记录保存。' : '撤回失败，请重试。'),
      isError: !outcome.ok,
    );
  }

  Future<void> _confirmCancelJournal(PendingJournalWrite op) async {
    final journals = widget.journalController;
    if (journals == null) return;
    final account = widget.authController.state.accountId;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('取消新增晨记？'),
        content: const Text('停止重试新增。若服务端已经收到，将核对原记录并尝试删除。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('保留'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('确认取消新增'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true ||
        account != widget.authController.state.accountId) {
      return;
    }
    // The foreground retry may have finished while the dialog was open.
    if (journals.pendingForDay(op.wakeDay)?.requestId != op.requestId) {
      _setBanner('晨记状态已更新，请核对最新记录。');
      return;
    }
    final outcome = await journals.cancelPendingCreation(op.wakeDay);
    if (!mounted || account != widget.authController.state.accountId) return;
    _setBanner(outcome.message ?? '请核对晨记状态。', isError: !outcome.ok);
  }

  Future<void> _confirmDiscardPending({
    required String title,
    required Future<SyncActionOutcome> Function() onDiscard,
  }) async {
    final account = widget.authController.state.accountId;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('放弃这条待同步记录？'),
        content: Text('将停止上传「$title」。若服务端已收到，将尝试删除，已获奖励不会被收回。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('保留'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('放弃记录'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true ||
        account != widget.authController.state.accountId) {
      return;
    }
    final outcome = await onDiscard();
    if (!mounted || account != widget.authController.state.accountId) return;
    _setBanner(outcome.message ?? '请核对最新记录。', isError: !outcome.ok);
  }

  Future<void> _confirmDeleteWorkout(WorkoutHistoryItemModel item) async {
    final account = widget.authController.state.accountId;
    final dayLabel = BeijingDateTime.dateLabelFromDayKey(item.activityDay);
    final durationLabel = BeijingDateTime.formatDurationChinese(item.seconds);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('删除这条运动记录？'),
        content: Text(
          '$dayLabel · ${item.displayTitle}（$durationLabel）\n'
          '删除后将重新计算当日与本周统计；已获得的「冠军星光奖杯」不会被收回。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('保留记录'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('确认删除'),
          ),
        ],
      ),
    );
    if (mounted && confirmed == true &&
        account == widget.authController.state.accountId) {
      final outcome =
          await widget.syncController.deleteConfirmedWorkout(item.workoutId);
      if (!mounted || account != widget.authController.state.accountId) return;
      _setBanner(
        outcome.message ?? (outcome.ok ? '已删除' : '删除失败'),
        isError: !outcome.ok,
      );
    }
  }

  Future<void> _confirmDeleteSleep(SleepHistoryItemModel item) async {
    final account = widget.authController.state.accountId;
    final dayLabel = BeijingDateTime.dateLabelFromDayKey(item.activityDay);
    final durationLabel = BeijingDateTime.formatDurationChinese(item.seconds);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('删除这条助眠记录？'),
        content: Text(
          '$dayLabel · 雨声与猫呼噜（$durationLabel）\n'
          '删除后将重新计算夜间回顾；已获得的「冠军星光奖杯」不会被收回。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('保留记录'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('确认删除'),
          ),
        ],
      ),
    );
    if (mounted && confirmed == true &&
        account == widget.authController.state.accountId) {
      final outcome = await widget.syncController
          .deleteConfirmedSleepSession(item.sessionId);
      if (!mounted || account != widget.authController.state.accountId) return;
      _setBanner(
        outcome.message ?? (outcome.ok ? '已删除' : '删除失败'),
        isError: !outcome.ok,
      );
    }
  }

  Future<void> _confirmDeleteJournal(JournalSummaryModel item) async {
    final jc = widget.journalController;
    if (jc == null) return;
    final dayLabel = BeijingDateTime.dateLabelFromDayKey(item.wakeDay);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('删除这条晨记？'),
        content: Text(
          '$dayLabel · ${item.moodLabel}\n'
          '删除后将刷新首页、助眠与近七日趋势；已获得的「冠军星光奖杯」不会被收回。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('保留记录'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('确认删除'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      final outcome = await jc.deleteJournal(item);
      _setBanner(
        outcome.message ?? (outcome.ok ? '已删除' : '删除失败'),
        isError: !outcome.ok,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge(<Listenable>[
        widget.authController,
        widget.syncController,
        ?widget.journalController,
        widget.themeController,
      ]),
      builder: (context, _) {
        final tokens = MochiThemeTokens.of(context);
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final auth = widget.authController.state;
        final sync = widget.syncController;
        final journals = widget.journalController;
        final journalCount = journals?.pendingCount ?? 0;

        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) widget.onBack();
          },
          child: Scaffold(
            backgroundColor: tokens.pageBackground,
            appBar: AppBar(
              backgroundColor:
                  isDark ? const Color(0xFF121C36) : tokens.pageBackground,
              surfaceTintColor: Colors.transparent,
              elevation: 0,
              leading: IconButton(
                tooltip: '返回',
                onPressed: widget.onBack,
                icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
              ),
              title: Text(
                '我的记录',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: tokens.textPrimary,
                ),
              ),
              actions: [
                if (auth.isLoggedIn)
                  TextButton(
                    onPressed: sync.loadingHistory
                        ? null
                        : () => sync.loadHistory(_category, reset: true),
                    child: const Text('刷新'),
                  ),
                IconButton(
                  tooltip: '主题模式',
                  onPressed: () =>
                      showThemeModeSheet(context, widget.themeController),
                  icon: MochiIcon(
                    MochiIconName.dayNight,
                    size: 20,
                    inkColor: tokens.textPrimary,
                  ),
                ),
              ],
            ),
            body: MochiPageBackdrop(
              child: SafeArea(
                top: false,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(17, 10, 17, 32),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (!auth.isLoggedIn)
                        _buildGuestPrompt(tokens)
                      else ...[
                        if (_bannerMessage != null) ...[
                          _StatusBanner(
                            message: _bannerMessage!,
                            isError: _bannerIsError,
                          ),
                          const SizedBox(height: 12),
                        ],
                        if (sync.revocationFrozen) ...[
                          _FrozenRevocationCard(
                            message: sync.revocationErrorMessage ??
                                '正在撤回保存授权，待同步队列已冻结，暂停上传业务记录。',
                            busy: widget.authController.isBusy,
                            onRetryRevoke: _confirmRetryRevoke,
                          ),
                          const SizedBox(height: 12),
                        ],
                        if (sync.hasPendingRecords || journalCount > 0) ...[
                          _PendingQueueCard(
                            sync: sync,
                            journals: journals,
                            onCancelJournal: _confirmCancelJournal,
                            frozen: sync.revocationFrozen,
                            onRetryWorkout: (id) async {
                              final out = await sync.retryPendingWorkout(id);
                              if (!mounted ||
                                  auth.accountId != widget.authController.state.accountId) {
                                return;
                              }
                              _setBanner(
                                out.message ?? (out.ok ? '已同步' : '仍待同步'),
                                isError: !out.ok,
                              );
                            },
                            onDiscardWorkout: (item) => _confirmDiscardPending(
                              title: item.displayTitle,
                              onDiscard: () => sync.discardPendingWorkout(
                                item.workoutId,
                                requestId: item.requestId,
                              ),
                            ),
                            onRetrySleep: (id) async {
                              final out =
                                  await sync.retryPendingSleepSession(id);
                              if (!mounted ||
                                  auth.accountId != widget.authController.state.accountId) {
                                return;
                              }
                              _setBanner(
                                out.message ?? (out.ok ? '已同步' : '仍待同步'),
                                isError: !out.ok,
                              );
                            },
                            onDiscardSleep: (item) => _confirmDiscardPending(
                              title: '雨声与猫呼噜',
                              onDiscard: () => sync.discardPendingSleepSession(
                                item.sessionId,
                                requestId: item.requestId,
                              ),
                            ),
                            onFlushAll: sync.revocationFrozen ||
                                    !auth.saveEnabled ||
                                    sync.flushing ||
                                    journals?.saving == true ||
                                    journals?.loading == true
                                ? null
                                : _retryPending,
                          ),
                          const SizedBox(height: 12),
                        ],
                        _CategorySwitcher(
                          selected: _category,
                          onSelect: _selectCategory,
                        ),
                        const SizedBox(height: 12),
                        if (sync.lastHistoryError != null) ...[
                          _StatusBanner(
                            message: sync.lastHistoryError!,
                            isError: true,
                          ),
                          const SizedBox(height: 12),
                        ],
                        _buildConfirmedSection(tokens, sync),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildGuestPrompt(MochiThemeTokens tokens) {
    return MochiWarmCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          const MochiAssetImage(
            'assets/images/ip_state_empty.webp',
            width: 96,
            height: 96,
          ),
          const SizedBox(height: 10),
          Text(
            '游客模式不保存云端历史',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: tokens.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '登录并开启「个人记录保存」授权后，可查看已确认的运动、助眠与晨记记录。',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12.5,
              height: 1.5,
              color: tokens.textSecondary,
            ),
          ),
          const SizedBox(height: 14),
          MochiGoldPillButton(
            label: '登录查看记录',
            expand: true,
            height: 46,
            onTap: widget.onOpenLogin,
          ),
        ],
      ),
    );
  }

  Widget _buildConfirmedSection(
    MochiThemeTokens tokens,
    RecordsSyncController sync,
  ) {
    switch (_category) {
      case RecordHistoryCategory.workouts:
        if (sync.historyWorkouts.isEmpty && !sync.loadingHistory) {
          return _EmptyHistoryCard(
            message: '暂无已确认的运动记录',
            footnote: widget.authController.state.saveEnabled
                ? '每次运动满 5 分钟并确认保存后显示在这里。'
                : '当前已关闭个人记录保存；仍可查看和删除历史已确认记录。',
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final item in sync.historyWorkouts) ...[
              _WorkoutHistoryTile(
                item: item,
                onDelete: () => _confirmDeleteWorkout(item),
              ),
              const SizedBox(height: 10),
            ],
            if (sync.loadingHistory)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 14),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (sync.workoutsHasMore)
              MochiGoldPillButton(
                label: '加载更多运动记录',
                outlined: true,
                expand: true,
                height: 44,
                onTap: () => sync.loadHistory(
                  RecordHistoryCategory.workouts,
                  reset: false,
                ),
              ),
          ],
        );

      case RecordHistoryCategory.sessions:
        if (sync.historySessions.isEmpty && !sync.loadingHistory) {
          return const _EmptyHistoryCard(
            message: '暂无已确认的助眠记录',
            footnote: '开启记录保存并听满 5 分钟后静默同步至此。',
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final item in sync.historySessions) ...[
              _SleepHistoryTile(
                item: item,
                onDelete: () => _confirmDeleteSleep(item),
              ),
              const SizedBox(height: 10),
            ],
            if (sync.loadingHistory)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 14),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (sync.sessionsHasMore)
              MochiGoldPillButton(
                label: '加载更多助眠记录',
                outlined: true,
                expand: true,
                height: 44,
                onTap: () => sync.loadHistory(
                  RecordHistoryCategory.sessions,
                  reset: false,
                ),
              ),
          ],
        );

      case RecordHistoryCategory.journals:
        if (sync.historyJournals.isEmpty && !sync.loadingHistory) {
          return _EmptyHistoryCard(
            message: '暂无已确认的晨记',
            footnote: widget.authController.state.saveEnabled
                ? '在「今日」或「昨晚记录」保存感受后显示在这里。'
                : '当前已关闭个人记录保存；仍可查看和删除历史已确认晨记。',
          );
        }
        final todayKey = widget.journalController?.todayDayKey ??
            BeijingDateTime.fromUtc(DateTime.now().toUtc()).dayKey;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final item in sync.historyJournals.where(
              (row) => widget.journalController?.pendingForDay(row.wakeDay) == null,
            )) ...[
              _JournalHistoryTile(
                item: item,
                editable: isJournalDayWithinRecent7Days(item.wakeDay, todayKey),
                onOpen: widget.onOpenJournal != null
                    ? () => widget.onOpenJournal!(item)
                    : null,
                onDelete: widget.journalController != null
                    ? () => _confirmDeleteJournal(item)
                    : null,
              ),
              const SizedBox(height: 10),
            ],
            if (sync.loadingHistory)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 14),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (sync.journalsHasMore)
              MochiGoldPillButton(
                label: '加载更多晨记',
                outlined: true,
                expand: true,
                height: 44,
                onTap: () => sync.loadHistory(
                  RecordHistoryCategory.journals,
                  reset: false,
                ),
              ),
            const SizedBox(height: 4),
            Text(
              '近 7 个自然日内的晨记可编辑或跨日移动；超过 7 日的记录支持只读查看与删除。',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: tokens.textTertiary),
            ),
          ],
        );
    }
  }
}

class _StatusBanner extends StatelessWidget {
  const _StatusBanner({required this.message, required this.isError});

  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
      decoration: BoxDecoration(
        color: isError
            ? (isDark ? const Color(0x36F87171) : const Color(0xFFFEE2E2))
            : (isDark ? const Color(0x2834D399) : const Color(0xFFDCFCE7)),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        message,
        style: TextStyle(
          fontSize: 12.5,
          height: 1.4,
          color: isError
              ? (isDark ? const Color(0xFFFCA5A5) : const Color(0xFF991B1B))
              : (isDark ? const Color(0xFF86EFAC) : const Color(0xFF166534)),
        ),
      ),
    );
  }
}

class _FrozenRevocationCard extends StatelessWidget {
  const _FrozenRevocationCard({
    required this.message,
    required this.busy,
    required this.onRetryRevoke,
  });

  final String message;
  final bool busy;
  final VoidCallback onRetryRevoke;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tokens = MochiThemeTokens.of(context);
    return MochiCard(
      key: const Key('records_frozen_revocation_card'),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '撤回保存授权未完成 · 队列已冻结',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: isDark ? const Color(0xFFFCA5A5) : const Color(0xFF991B1B),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            message,
            style: TextStyle(
              fontSize: 12.5,
              height: 1.45,
              color: tokens.textSecondary,
            ),
          ),
          const SizedBox(height: 10),
          MochiGoldPillButton(
            key: const Key('records_retry_revoke_btn'),
            label: busy ? '正在重试撤回…' : '重试撤回保存授权',
            expand: true,
            height: 42,
            onTap: busy ? null : onRetryRevoke,
          ),
        ],
      ),
    );
  }
}

class _PendingQueueCard extends StatelessWidget {
  const _PendingQueueCard({
    required this.sync,
    required this.frozen,
    required this.journals,
    required this.onCancelJournal,
    required this.onRetryWorkout,
    required this.onDiscardWorkout,
    required this.onRetrySleep,
    required this.onDiscardSleep,
    required this.onFlushAll,
  });

  final RecordsSyncController sync;
  final JournalController? journals;
  final ValueChanged<PendingJournalWrite> onCancelJournal;
  final bool frozen;
  final ValueChanged<String> onRetryWorkout;
  final ValueChanged<PendingWorkoutSyncItem> onDiscardWorkout;
  final ValueChanged<String> onRetrySleep;
  final ValueChanged<PendingSleepSyncItem> onDiscardSleep;
  final VoidCallback? onFlushAll;

  @override
  Widget build(BuildContext context) {
    final tokens = MochiThemeTokens.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return MochiWarmCard(
      key: const Key('records_pending_queue_card'),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              Text(
                '待同步队列（${sync.totalPendingCount + (journals?.pendingCount ?? 0)}）',
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                  color: tokens.textPrimary,
                ),
              ),
              if (onFlushAll != null)
                TextButton(
                  key: const Key('records_flush_all_btn'),
                  onPressed: onFlushAll,
                  child: const Text('全部重试'),
                ),
            ],
          ),
          Text(
            '待同步记录不计入已确认统计、本周打卡或奖杯解锁。',
            style: TextStyle(
              fontSize: 11.5,
              color: isDark ? const Color(0xFFFFCB80) : const Color(0xFFA1500A),
            ),
          ),
          const SizedBox(height: 8),
          if (journals != null)
            for (final op in journals!.pendingWrites) ...[
              _PendingRow(
                badge: op.cancelRequested ? '待核实删除 · 晨记' : '待同步 · 晨记',
                discardLabel: '取消新增',
                onDiscard: !frozen && !op.cancelRequested &&
                        op.expectedVersion == 0 && op.toWakeDay == null
                    ? () => onCancelJournal(op)
                    : null,
                title: '${BeijingDateTime.dateLabelFromDayKey(op.displayDay)} · ${op.preview.moodLabel}',
                subtitle: op.toWakeDay != null
                    ? '从${BeijingDateTime.dateLabelFromDayKey(op.wakeDay)}移至此日'
                    : (op.preview.bedDurationMin != null
                        ? '卧床 ${formatJournalBedDurationChinese(op.preview.bedDurationMin!)}'
                        : '未填写卧床时间'),
              ),
              const SizedBox(height: 8),
            ],
          for (final item in sync.pendingWorkouts) ...[
            _PendingRow(
              badge: item.cancelRequested ? '待核实删除 · 运动' : '待同步 · 运动',
              title:
                  '${item.displayTitle} · ${BeijingDateTime.formatMmSs(item.seconds)}',
              subtitle:
                  '${BeijingDateTime.dateLabelFromDayKey(item.activityDay)}'
                  '${item.lastErrorMessage != null ? ' · ${item.lastErrorMessage}' : ''}',
              retryEnabled: !frozen && !item.blockedPermanent,
              onRetry: () => onRetryWorkout(item.workoutId),
              onDiscard: !frozen && !item.cancelRequested
                  ? () => onDiscardWorkout(item)
                  : null,
            ),
            const SizedBox(height: 8),
          ],
          for (final item in sync.pendingSessions) ...[
            _PendingRow(
              badge: item.cancelRequested ? '待核实删除 · 助眠' : '待同步 · 助眠',
              title:
                  '雨声与猫呼噜 · ${BeijingDateTime.formatMmSs(item.seconds)}',
              subtitle:
                  '${BeijingDateTime.dateLabelFromDayKey(item.activityDay)}'
                  '${item.lastErrorMessage != null ? ' · ${item.lastErrorMessage}' : ''}',
              retryEnabled: !frozen && !item.blockedPermanent,
              onRetry: () => onRetrySleep(item.sessionId),
              onDiscard: !frozen && !item.cancelRequested
                  ? () => onDiscardSleep(item)
                  : null,
            ),
            const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }
}

class _PendingRow extends StatelessWidget {
  const _PendingRow({
    required this.badge,
    required this.title,
    required this.subtitle,
    this.retryEnabled = false,
    this.onRetry,
    this.onDiscard,
    this.discardLabel = '放弃',
  });

  final String badge;
  final String title;
  final String subtitle;
  final bool retryEnabled;
  final VoidCallback? onRetry;
  final VoidCallback? onDiscard;
  final String discardLabel;

  @override
  Widget build(BuildContext context) {
    final tokens = MochiThemeTokens.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: isDark ? const Color(0x38253050) : const Color(0xCCFFFFFF),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: tokens.dividerColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0x28FBA747)
                      : const Color(0xFFFFF0D7),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  badge,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: isDark
                        ? const Color(0xFFFFCB80)
                        : const Color(0xFFA1500A),
                  ),
                ),
              ),
              Text(
                title,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: tokens.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: TextStyle(
              fontSize: 11.5,
              height: 1.4,
              color: tokens.textSecondary,
            ),
          ),
          if (onRetry != null || onDiscard != null)
            Wrap(
              spacing: 8,
              children: [
                if (onRetry != null)
                  TextButton(
                    onPressed: retryEnabled ? onRetry : null,
                    child: const Text('重试'),
                  ),
                if (onDiscard != null)
                  TextButton(
                    onPressed: onDiscard,
                    child: Text(discardLabel),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _CategorySwitcher extends StatelessWidget {
  const _CategorySwitcher({
    required this.selected,
    required this.onSelect,
  });

  final RecordHistoryCategory selected;
  final ValueChanged<RecordHistoryCategory> onSelect;

  @override
  Widget build(BuildContext context) {
    final tokens = MochiThemeTokens.of(context);
    final items = const <(RecordHistoryCategory, String)>[
      (RecordHistoryCategory.workouts, '运动'),
      (RecordHistoryCategory.sessions, '助眠'),
      (RecordHistoryCategory.journals, '晨记'),
    ];
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final entry in items)
          ChoiceChip(
            key: Key('records_tab_${entry.$1.wireValue}'),
            label: Text(entry.$2),
            selected: selected == entry.$1,
            onSelected: (_) => onSelect(entry.$1),
            labelStyle: TextStyle(
              fontWeight: FontWeight.w700,
              color: selected == entry.$1
                  ? tokens.amberText
                  : tokens.textSecondary,
            ),
          ),
      ],
    );
  }
}

class _WorkoutHistoryTile extends StatelessWidget {
  const _WorkoutHistoryTile({
    required this.item,
    required this.onDelete,
  });

  final WorkoutHistoryItemModel item;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final tokens = MochiThemeTokens.of(context);
    final bjtStart = BeijingDateTime.fromUtc(
      DateTime.fromMillisecondsSinceEpoch(item.startAtMs, isUtc: true),
    );
    final startHm =
        '${bjtStart.hour.toString().padLeft(2, '0')}:${bjtStart.minute.toString().padLeft(2, '0')}';
    final endReasonLabel = WorkoutEndReason.fromWire(item.endReason).displayLabel;

    return MochiCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${item.displayTitle} · ${BeijingDateTime.formatMmSs(item.seconds)}',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: tokens.textPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${BeijingDateTime.dateLabelFromDayKey(item.activityDay)} $startHm · $endReasonLabel · 已确认',
                  style: TextStyle(
                    fontSize: 12,
                    color: tokens.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            key: Key('delete_workout_${item.workoutId}'),
            onPressed: onDelete,
            child: const Text('删除'),
          ),
        ],
      ),
    );
  }
}

class _SleepHistoryTile extends StatelessWidget {
  const _SleepHistoryTile({
    required this.item,
    required this.onDelete,
  });

  final SleepHistoryItemModel item;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final tokens = MochiThemeTokens.of(context);
    final bjtStart = BeijingDateTime.fromUtc(
      DateTime.fromMillisecondsSinceEpoch(item.startAtMs, isUtc: true),
    );
    final startHm =
        '${bjtStart.hour.toString().padLeft(2, '0')}:${bjtStart.minute.toString().padLeft(2, '0')}';

    return MochiCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '雨声与猫呼噜 · ${BeijingDateTime.formatMmSs(item.seconds)}',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: tokens.textPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${BeijingDateTime.dateLabelFromDayKey(item.activityDay)} $startHm · ${item.displayEndReason} · 已确认',
                  style: TextStyle(
                    fontSize: 12,
                    color: tokens.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            key: Key('delete_sleep_${item.sessionId}'),
            onPressed: onDelete,
            child: const Text('删除'),
          ),
        ],
      ),
    );
  }
}

class _JournalHistoryTile extends StatelessWidget {
  const _JournalHistoryTile({
    required this.item,
    required this.editable,
    this.onOpen,
    this.onDelete,
  });

  final JournalSummaryModel item;
  final bool editable;
  final VoidCallback? onOpen;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final tokens = MochiThemeTokens.of(context);
    final durText = item.bedDurationMin != null
        ? '卧床 ${formatJournalBedDurationChinese(item.bedDurationMin!)}'
        : '未填写卧床时间';
    return MochiCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      onTap: onOpen,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${BeijingDateTime.dateLabelFromDayKey(item.wakeDay)} · ${item.moodLabel}',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: tokens.textPrimary,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            '$durText · 已确认（${editable ? '可编辑' : '超过7日只读'}）',
            style: TextStyle(fontSize: 12, color: tokens.textSecondary),
          ),
          if (onOpen != null || onDelete != null) ...[
            const SizedBox(height: 4),
            Wrap(
              spacing: 8,
              children: [
                if (onOpen != null)
                  TextButton(
                    key: Key('open_journal_${item.journalId}'),
                    onPressed: onOpen,
                    child: Text(editable ? '编辑' : '查看'),
                  ),
                if (onDelete != null)
                  TextButton(
                    key: Key('delete_journal_${item.journalId}'),
                    onPressed: onDelete,
                    child: const Text('删除'),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _EmptyHistoryCard extends StatelessWidget {
  const _EmptyHistoryCard({
    required this.message,
    required this.footnote,
  });

  final String message;
  final String footnote;

  @override
  Widget build(BuildContext context) {
    final tokens = MochiThemeTokens.of(context);
    return MochiCard(
      padding: const EdgeInsets.all(22),
      child: Column(
        children: [
          const MochiAssetImage(
            'assets/images/ip_state_empty.webp',
            width: 84,
            height: 84,
          ),
          const SizedBox(height: 8),
          Text(
            message,
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w700,
              color: tokens.textPrimary,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            footnote,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              height: 1.45,
              color: tokens.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
