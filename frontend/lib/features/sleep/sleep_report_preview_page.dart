import 'package:material_ui/material_ui.dart';

import '../../core/auth/auth_controller.dart';
import '../../core/journal/journal_controller.dart';
import '../../core/journal/journal_models.dart';
import '../../core/sync/records_models.dart';
import '../../core/sync/records_sync_controller.dart';
import '../../core/theme/mochi_theme.dart';
import '../../core/theme/theme_controller.dart';
import '../../core/time/beijing_clock.dart';
import '../../core/widgets/mochi_asset_image.dart';
import '../../core/widgets/mochi_icons.dart';
import '../../core/widgets/mochi_surfaces.dart';
import '../theme/theme_mode_sheet.dart';
import 'journal_seven_day_strip.dart';

/// 08 Morning Journal editor, 7-day trend & confirmed nightly recap (APP-14).
class SleepReportPreviewPage extends StatefulWidget {
  const SleepReportPreviewPage({
    super.key,
    required this.clock,
    required this.themeController,
    required this.onBack,
    this.authController,
    this.syncController,
    this.journalController,
    this.onRequestLogin,
    this.onOpenDataPrivacy,
    this.forceNightSurface = true,
  });

  final AppClock clock;
  final ThemeController themeController;
  final VoidCallback onBack;
  final AuthController? authController;
  final RecordsSyncController? syncController;
  final JournalController? journalController;
  final Future<bool> Function()? onRequestLogin;
  final VoidCallback? onOpenDataPrivacy;
  final bool forceNightSurface;

  @override
  State<SleepReportPreviewPage> createState() => _SleepReportPreviewPageState();
}

class _SleepReportPreviewPageState extends State<SleepReportPreviewPage> {
  String? _statusMessage;
  bool _statusIsError = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final isLoggedIn = widget.authController?.state.isLoggedIn ?? false;
      if (isLoggedIn && widget.journalController != null) {
        widget.journalController!.loadRecentSevenDays();
      }
    });
  }

  void _setStatus(String message, {bool isError = false}) {
    if (!mounted) return;
    setState(() {
      _statusMessage = message;
      _statusIsError = isError;
    });
  }

  Future<void> _onTapMood(JournalMood mood, String wakeDay) async {
    final jc = widget.journalController;
    final isLoggedIn = widget.authController?.state.isLoggedIn ?? false;
    if (jc == null) {
      if (!isLoggedIn && widget.onRequestLogin != null) {
        await widget.onRequestLogin!();
        return;
      }
      if (!mounted) return;
      await showHonestBoundaryNotice(
        context,
        title: '需要登录保存晨记',
        message: '当前为游客体验模式，暂不支持保存「${mood.label}」感受。',
      );
      return;
    }

    if (!isJournalDayWithinRecent7Days(wakeDay, jc.todayDayKey)) {
      _setStatus('超过近 7 个自然日的晨记仅支持查看或删除，无法修改。', isError: true);
      return;
    }

    jc.stageMood(wakeDay, mood);
    _setStatus('已暂存「${mood.label}」草稿（点击下方「保存晨记」确认写入）。');
  }

  Future<void> _onSaveDraft(String wakeDay) async {
    final jc = widget.journalController;
    if (jc == null) return;
    final outcome = await jc.saveDraftForDay(wakeDay);
    if (!mounted) return;
    if (outcome.requiresLogin && widget.onRequestLogin != null) {
      final loggedIn = await widget.onRequestLogin!();
      if (!mounted) return;
      if (loggedIn) {
        _setStatus('已登录，草稿已保留；确认后可点击「保存晨记」。');
      } else {
        _setStatus('已取消登录，当前感受草稿已保留。');
      }
      return;
    }
    if (jc.pendingForDay(wakeDay) != null) {
      setState(() => _statusMessage = null);
      return;
    }
    _setStatus(
      outcome.message ?? (outcome.ok ? '已保存晨记。' : '保存未能完成。'),
      isError: !outcome.ok,
    );
  }

  Future<void> _onPickTimes(String wakeDay) async {
    final jc = widget.journalController;
    if (jc == null) return;
    final wakeDate = BeijingDateTime.parseDayKey(wakeDay);
    final prevDate = DateTime.utc(wakeDate.year, wakeDate.month, wakeDate.day - 1);

    final draft = jc.draftForDay(wakeDay);
    final confirmed = jc.confirmedForDay(wakeDay);
    final existingBedMs = draft?.timesEdited == true ? draft?.bedAtMs : confirmed?.bedAtMs;
    final existingWakeMs = draft?.timesEdited == true ? draft?.wakeAtMs : confirmed?.wakeAtMs;

    final initialBedBjt = existingBedMs != null
        ? BeijingDateTime.fromUtc(
            DateTime.fromMillisecondsSinceEpoch(existingBedMs, isUtc: true),
          )
        : BeijingDateTime.fromDate(prevDate.year, prevDate.month, prevDate.day, 23, 0);
    final initialWakeBjt = existingWakeMs != null
        ? BeijingDateTime.fromUtc(
            DateTime.fromMillisecondsSinceEpoch(existingWakeMs, isUtc: true),
          )
        : BeijingDateTime.fromDate(wakeDate.year, wakeDate.month, wakeDate.day, 7, 0);

    // 1. Pick bed date (allowed from D-10 to wakeDay so D-7 bed time for D-6 works cleanly).
    final bedDatePicked = await showDatePicker(
      context: context,
      helpText: '选择入睡日期（北京时间）',
      initialDate: DateTime(initialBedBjt.year, initialBedBjt.month, initialBedBjt.day),
      firstDate: DateTime(wakeDate.year, wakeDate.month, wakeDate.day - 10),
      lastDate: DateTime(wakeDate.year, wakeDate.month, wakeDate.day),
    );
    if (!mounted || bedDatePicked == null) return;

    // 2. Pick bed time.
    final bedTimePicked = await showTimePicker(
      context: context,
      helpText: '选择入睡时间',
      initialTime: TimeOfDay(hour: initialBedBjt.hour, minute: initialBedBjt.minute),
    );
    if (!mounted || bedTimePicked == null) return;

    // 3. Pick wake time (wake date stays anchored to locked wakeDay per APP-13).
    final wakeTimePicked = await showTimePicker(
      context: context,
      helpText: '选择 ${BeijingDateTime.dateLabelFromDayKey(wakeDay)} 的醒来时间',
      initialTime: TimeOfDay(hour: initialWakeBjt.hour, minute: initialWakeBjt.minute),
    );
    if (!mounted || wakeTimePicked == null) return;

    final bedAtMs = BeijingDateTime.fromDate(
      bedDatePicked.year,
      bedDatePicked.month,
      bedDatePicked.day,
      bedTimePicked.hour,
      bedTimePicked.minute,
    ).toUtc().millisecondsSinceEpoch;
    final wakeAtMs = BeijingDateTime.fromDate(
      wakeDate.year,
      wakeDate.month,
      wakeDate.day,
      wakeTimePicked.hour,
      wakeTimePicked.minute,
    ).toUtc().millisecondsSinceEpoch;

    if (wakeAtMs <= bedAtMs) {
      _setStatus('醒来时间必须晚于入睡时间，请重新选择。', isError: true);
      return;
    }

    jc.stageTimes(wakeDay, bedAtMs: bedAtMs, wakeAtMs: wakeAtMs);
    final over16h = isJournalBedDurationOver16Hours(bedAtMs, wakeAtMs);
    _setStatus(
      over16h
          ? '卧床时间超过 16 小时，请核对日期是否选对（仍可正常保存）。'
          : '已更新卧床时间草稿，点击「保存晨记」确认写入。',
      isError: false,
    );
  }

  Future<void> _onMoveJournal(JournalSummaryModel source) async {
    final jc = widget.journalController;
    if (jc == null) return;
    final candidates = journalRecentSevenDayKeys(jc.todayDayKey)
        .where((d) => d != source.wakeDay)
        .toList(growable: false);
    final targetDay = await showModalBottomSheet<String>(
      context: context,
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '将 ${BeijingDateTime.dateLabelFromDayKey(source.wakeDay)} 的晨记移动到…',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 6),
                const Text(
                  '如果目标日期已有晨记，不会自动覆盖；若原记录带有醒来时间，请先调整或清空时间。',
                  style: TextStyle(fontSize: 12.5, height: 1.45),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final dayKey in candidates)
                      ActionChip(
                        key: Key('journal_move_target_$dayKey'),
                        label: Text(
                          '${BeijingDateTime.dateLabelFromDayKey(dayKey)}（周${BeijingDateTime.weekdayLabelFromDayKey(dayKey)}）'
                          '${jc.pendingForDay(dayKey) != null ? ' · 待同步' : jc.confirmedForDay(dayKey) != null ? ' · 已有记录' : ''}',
                        ),
                        onPressed: jc.pendingForDay(dayKey) == null
                            ? () => Navigator.of(sheetContext).pop(dayKey)
                            : null,
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
    if (!mounted || targetDay == null) return;
    final outcome = await jc.moveJournal(source: source, toWakeDay: targetDay);
    if (!mounted) return;
    if (jc.pendingForDay(source.wakeDay) != null) {
      setState(() => _statusMessage = null);
      return;
    }
    _setStatus(
      outcome.message ?? (outcome.ok ? '已移动晨记。' : '移动失败。'),
      isError: !outcome.ok,
    );
  }

  Future<void> _onConfirmDelete(JournalSummaryModel item) async {
    final jc = widget.journalController;
    if (jc == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('删除这条晨记？'),
        content: Text(
          '${BeijingDateTime.dateLabelFromDayKey(item.wakeDay)} · ${item.moodLabel}\n'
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
    if (!mounted || confirmed != true) return;
    final outcome = await jc.deleteJournal(item);
    _setStatus(
      outcome.message ?? (outcome.ok ? '已删除晨记。' : '删除失败。'),
      isError: !outcome.ok,
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge(<Listenable>[
        widget.themeController,
        ?widget.authController,
        ?widget.syncController,
        ?widget.journalController,
      ]),
      builder: (context, _) {
        final tokens = MochiThemeTokens.of(context);
        final useNight =
            widget.forceNightSurface || Theme.of(context).brightness == Brightness.dark;
        final pageBg = useNight ? const Color(0xFF0D1324) : tokens.pageBackground;
        final titleInk = useNight ? Colors.white : tokens.textPrimary;
        final subInk = useNight ? const Color(0xFFB5C1DB) : tokens.textSecondary;

        final auth = widget.authController?.state;
        final isLoggedIn = auth?.isLoggedIn ?? false;
        final saveEnabled = auth?.saveEnabled ?? false;
        final jc = widget.journalController;
        final todayKey = jc?.todayDayKey ?? BeijingDateTime.fromUtc(widget.clock.nowUtc()).dayKey;
        final activeWakeDay = jc?.activeWakeDay ?? todayKey;
        final pending = jc?.pendingForDay(activeWakeDay);
        final editable = pending == null &&
            isJournalDayWithinRecent7Days(activeWakeDay, todayKey);
        // Keep previews out of write operations, including both days of a move.
        final displayed = jc?.displayForDay(activeWakeDay);
        final confirmed = pending == null ? jc?.confirmedForDay(activeWakeDay) : null;
        final draft = pending == null ? jc?.draftForDay(activeWakeDay) : null;
        final conflict = pending == null ? jc?.conflictForDay(activeWakeDay) : null;
        final effectiveMood = draft?.mood ??
            (displayed != null ? JournalMood.tryFromWire(displayed.mood) : null);

        final String dayStatus;
        if (!isLoggedIn) {
          dayStatus = '游客模式 · 选定感受可保留至登录';
        } else if (pending != null) {
          dayStatus = pending.cancelRequested ? '晨记待核实删除' : '本机已记录 · 待同步';
        } else if (!editable) {
          dayStatus = '超出近 7 日窗口 · 仅可查看或删除';
        } else if (draft != null) {
          dayStatus = '编辑日期已锁定 · 本地草稿未保存';
        } else if (confirmed != null) {
          dayStatus = '已确认晨记 · 版本 v${confirmed.version}';
        } else {
          dayStatus = '尚未记录这一晚';
        }
        final effectiveBedMs = (draft != null && draft.timesEdited)
            ? draft.bedAtMs
            : displayed?.bedAtMs;
        final effectiveWakeMs = (draft != null && draft.timesEdited)
            ? draft.wakeAtMs
            : displayed?.wakeAtMs;
        final effectiveDurationMin =
            journalBedDurationMinutes(effectiveBedMs, effectiveWakeMs);
        final over16h = isJournalBedDurationOver16Hours(effectiveBedMs, effectiveWakeMs);

        final sevenDayPoints = jc?.sevenDayPoints ??
            journalRecentSevenDayKeys(todayKey)
                .map(
                  (key) => JournalSevenDayPoint(
                    dayKey: key,
                    weekdayLabel: BeijingDateTime.weekdayLabelFromDayKey(key),
                    isToday: key == todayKey,
                  ),
                )
                .toList(growable: false);
        final avgBedMin = jc?.sevenDayAverageBedDurationMin;
        final summary = isLoggedIn ? widget.syncController?.homeSummary : null;
        final hasNightFacts = ((summary?.nightStretchSeconds ?? 0) > 0) ||
            ((summary?.nightSleepSeconds ?? 0) > 0);

        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) widget.onBack();
          },
          child: Scaffold(
            backgroundColor: pageBg,
            extendBodyBehindAppBar: true,
            appBar: AppBar(
              backgroundColor: Colors.transparent,
              surfaceTintColor: Colors.transparent,
              elevation: 0,
              foregroundColor: titleInk,
              leading: IconButton(
                tooltip: '返回',
                onPressed: widget.onBack,
                icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
              ),
              title: Text(
                '昨晚记录',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: titleInk,
                ),
              ),
              actions: [
                if (isLoggedIn && jc != null)
                  IconButton(
                    tooltip: '刷新晨记',
                    onPressed: jc.loading ? null : () => jc.loadRecentSevenDays(),
                    icon: const Icon(Icons.refresh_rounded, size: 21),
                  ),
                IconButton(
                  tooltip: '主题模式',
                  onPressed: () =>
                      showThemeModeSheet(context, widget.themeController),
                  icon: MochiIcon(
                    MochiIconName.dayNight,
                    size: 21,
                    inkColor: titleInk,
                  ),
                ),
              ],
            ),
            body: Stack(
              children: [
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  height: 310,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      const MochiAssetImage(
                        'assets/images/scene_sleep_deep.webp',
                        fit: BoxFit.cover,
                        alignment: Alignment.bottomCenter,
                      ),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: useNight
                                ? const <Color>[
                                    Color(0x6605071F),
                                    Color(0x00080E22),
                                    Color(0x000D1324),
                                    Color(0xFF0D1324),
                                  ]
                                : <Color>[
                                    const Color(0x38FFFFFF),
                                    const Color(0x00FFFFFF),
                                    pageBg.withValues(alpha: 0.72),
                                    pageBg,
                                  ],
                            stops: const <double>[0.0, 0.36, 0.66, 0.97],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                SafeArea(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(17, 88, 17, 30),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Align(
                          alignment: Alignment.centerRight,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                '${BeijingDateTime.dateLabelFromDayKey(activeWakeDay)} · 周${BeijingDateTime.weekdayLabelFromDayKey(activeWakeDay)}',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: titleInk,
                                  shadows: useNight
                                      ? const <Shadow>[
                                          Shadow(color: Colors.black, blurRadius: 8),
                                        ]
                                      : null,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                dayStatus,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: useNight ? const Color(0xFFE0E5FA) : subInk,
                                  shadows: useNight
                                      ? const <Shadow>[
                                          Shadow(color: Colors.black, blurRadius: 6),
                                        ]
                                      : null,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        if (pending != null && jc != null) ...[
                          _JournalNoticeBanner(
                            key: const Key('journal_pending_banner'),
                            message: pending.cancelRequested
                                ? '已停止重试新增，待联网核实删除结果。'
                                : pending.toWakeDay == null
                                    ? '晨记待同步，确认后可继续编辑。'
                                    : '晨记从${BeijingDateTime.dateLabelFromDayKey(pending.wakeDay)}'
                                        '移至${BeijingDateTime.dateLabelFromDayKey(pending.displayDay)}，待同步。',
                            tone: _BannerTone.info,
                            useNight: useNight,
                            actionLabel: '重试同步',
                            onAction: jc.saving || jc.loading
                                ? null
                                : () async {
                                    await jc.flushPendingQueue();
                                    if (!context.mounted || jc.activeWakeDay != activeWakeDay) return;
                                    if (jc.pendingForDay(activeWakeDay) != null) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        const SnackBar(content: Text('仍待同步，请检查网络后重试。')),
                                      );
                                    }
                                  },
                          ),
                          const SizedBox(height: 10),
                        ] else if (_statusMessage != null) ...[
                          _JournalNoticeBanner(
                            key: const Key('journal_status_banner'),
                            message: _statusMessage!,
                            tone: _statusIsError
                                ? _BannerTone.error
                                : _BannerTone.info,
                            useNight: useNight,
                          ),
                          const SizedBox(height: 10),
                        ],
                        if (conflict != null) ...[
                          _JournalConflictCard(
                            conflict: conflict,
                            useNight: useNight,
                            busy: jc?.saving ?? false,
                            onUseServerLatest: () =>
                                jc?.resolveConflictUseServerLatest(activeWakeDay),
                            onRetryOverwrite:
                                jc?.canRetryConflict(activeWakeDay) == true
                                    ? () async {
                                        final out = await jc
                                            ?.retryDraftWithLatestServerVersion(
                                          activeWakeDay,
                                        );
                                        if (out != null) {
                                          _setStatus(
                                            out.message ?? '已处理冲突。',
                                            isError: !out.ok,
                                          );
                                        }
                                      }
                                    : null,
                          ),
                          const SizedBox(height: 10),
                        ],
                        if (isLoggedIn && !saveEnabled && editable) ...[
                          _JournalNoticeBanner(
                            key: const Key('journal_consent_banner'),
                            message: '当前未开启「个人记录保存」，仍可查看和删除历史晨记；开启后可保存编辑。',
                            tone: _BannerTone.warning,
                            useNight: useNight,
                            actionLabel:
                                widget.onOpenDataPrivacy != null ? '去开启' : null,
                            onAction: widget.onOpenDataPrivacy,
                          ),
                          const SizedBox(height: 10),
                        ],
                        if (jc != null) ...[
                          _RecentDayChipRow(
                            points: sevenDayPoints,
                            selectedDayKey: activeWakeDay,
                            useNight: useNight,
                            onSelectDay: (dayKey) {
                              setState(() => _statusMessage = null);
                              jc.selectWakeDay(dayKey);
                            },
                          ),
                          const SizedBox(height: 12),
                        ],
                        // Main editor card
                        MochiCard(
                          glassNight: useNight,
                          forceDark: useNight,
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                activeWakeDay == todayKey
                                    ? '今天醒来感觉怎么样？'
                                    : '${BeijingDateTime.dateLabelFromDayKey(activeWakeDay)} 醒来感觉怎么样？',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: titleInk,
                                ),
                              ),
                              const SizedBox(height: 12),
                              _MoodSelectorRow(
                                selectedMood: effectiveMood,
                                useNight: useNight,
                                enabled: editable,
                                onSelect: (mood) => _onTapMood(mood, activeWakeDay),
                              ),
                              const SizedBox(height: 14),
                              Divider(
                                color: useNight
                                    ? const Color(0x28B5C1DB)
                                    : tokens.dividerColor,
                              ),
                              const SizedBox(height: 10),
                              Wrap(
                                alignment: WrapAlignment.spaceBetween,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                spacing: 8,
                                runSpacing: 6,
                                children: [
                                  Text(
                                    '卧床时间（可选）',
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: titleInk,
                                    ),
                                  ),
                                  if (effectiveDurationMin != null)
                                    Text(
                                      '卧床 ${formatJournalBedDurationChinese(effectiveDurationMin)}',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        color: useNight
                                            ? const Color(0xFFFFCE7B)
                                            : tokens.amberText,
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                (effectiveBedMs != null && effectiveWakeMs != null)
                                    ? '入睡：${formatJournalBeijingDateHm(effectiveBedMs)}\n醒来：${formatJournalBeijingDateHm(effectiveWakeMs)}'
                                    : (draft?.clearTimes == true
                                        ? '保存时将清空原有卧床时间。'
                                        : '未填写卧床时间（不按 0 小时参与平均计算）。'),
                                style: TextStyle(
                                  fontSize: 12.5,
                                  height: 1.5,
                                  color: subInk,
                                ),
                              ),
                              if (over16h) ...[
                                const SizedBox(height: 8),
                                _JournalNoticeBanner(
                                  key: const Key('journal_over_16h_banner'),
                                  message: '这次卧床时长超过 16 小时，请留意是否选错入睡日期（仍可正常保存）。',
                                  tone: _BannerTone.warning,
                                  useNight: useNight,
                                ),
                              ],
                              if (editable && jc != null) ...[
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    OutlinedButton.icon(
                                      key: const Key('journal_pick_times_btn'),
                                      onPressed: () => _onPickTimes(activeWakeDay),
                                      icon: const Icon(Icons.schedule_rounded, size: 17),
                                      label: const Text('设置时间'),
                                    ),
                                    if (effectiveBedMs != null ||
                                        confirmed?.bedAtMs != null)
                                      TextButton(
                                        key: const Key('journal_clear_times_btn'),
                                        onPressed: () {
                                          jc.stageClearTimes(activeWakeDay);
                                          _setStatus('已标记清空时间，点击「保存晨记」确认生效。');
                                        },
                                        child: const Text('清空时间'),
                                      ),
                                  ],
                                ),
                              ],
                              if (jc != null && editable) ...[
                                const SizedBox(height: 14),
                                MochiGoldPillButton(
                                  key: const Key('journal_save_btn'),
                                  label: jc.saving
                                      ? '正在保存…'
                                      : (isLoggedIn
                                          ? '保存晨记'
                                          : '登录并保存晨记'),
                                  expand: true,
                                  height: 44,
                                  onTap: (jc.saving || draft == null)
                                      ? null
                                      : () => _onSaveDraft(activeWakeDay),
                                ),
                                if (draft != null) ...[
                                  const SizedBox(height: 8),
                                  Center(
                                    child: TextButton(
                                      key: const Key('journal_discard_draft_btn'),
                                      onPressed: () async {
                                        await jc.discardDraft(activeWakeDay);
                                        _setStatus('已放弃当前未保存草稿。');
                                      },
                                      child: const Text('放弃未保存草稿'),
                                    ),
                                  ),
                                ],
                              ],
                              if (confirmed != null && jc != null) ...[
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 10,
                                  runSpacing: 6,
                                  children: [
                                    if (editable)
                                      TextButton.icon(
                                        key: const Key('journal_move_btn'),
                                        onPressed: jc.saving
                                            ? null
                                            : () => _onMoveJournal(confirmed),
                                        icon: const Icon(
                                          Icons.swap_horiz_rounded,
                                          size: 18,
                                        ),
                                        label: const Text('移至其他日期'),
                                      ),
                                    TextButton.icon(
                                      key: const Key('journal_delete_btn'),
                                      onPressed: jc.saving
                                          ? null
                                          : () => _onConfirmDelete(confirmed),
                                      icon: const Icon(
                                        Icons.delete_outline_rounded,
                                        size: 18,
                                      ),
                                      label: const Text('删除晨记'),
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        // Real 7-day trend & bed-duration chart
                        MochiCard(
                          glassNight: useNight,
                          forceDark: useNight,
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Wrap(
                                alignment: WrapAlignment.spaceBetween,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                spacing: 8,
                                runSpacing: 4,
                                children: [
                                  Text(
                                    '近七天醒来感受',
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: titleInk,
                                    ),
                                  ),
                                  Text(
                                    avgBedMin != null
                                        ? '平均卧床 ${formatJournalBedDurationChinese(avgBedMin)}'
                                        : '暂无完整时间记录',
                                    key: const Key('journal_avg_duration_label'),
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: useNight
                                          ? const Color(0xFFFFCE7B)
                                          : tokens.amberText,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              JournalSevenDayStrip(
                                points: sevenDayPoints,
                                pendingDays: {
                                  if (jc != null)
                                    for (final op in jc.pendingWrites) op.displayDay,
                                },
                                useNight: useNight,
                                selectedDayKey: activeWakeDay,
                                onSelectDay: jc != null
                                    ? (dayKey) {
                                        setState(() => _statusMessage = null);
                                        jc.selectWakeDay(dayKey);
                                      }
                                    : null,
                              ),
                              const SizedBox(height: 10),
                              _MoodLegendRow(useNight: useNight),
                              const SizedBox(height: 14),
                              Text(
                                '近七天卧床时长（仅展示已填时间）',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: subInk,
                                ),
                              ),
                              const SizedBox(height: 8),
                              _BedDurationBars(
                                points: sevenDayPoints,
                                useNight: useNight,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                isLoggedIn
                                    ? '缺失天数自动留空断开；未填卧床时间的记录不绘制 0 小时柱、不参与平均值计算。'
                                    : '游客模式暂无云端记录；登录并保存晨记后展示真实近七日趋势。',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  height: 1.45,
                                  color: subInk,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        // Confirmed nightly activity recap ([D-1 18:00, D 04:00))
                        MochiCard(
                          glassNight: useNight,
                          forceDark: useNight,
                          padding: const EdgeInsets.all(15),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '昨晚夜间回顾（已确认）',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: titleInk,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '统计区间：昨日 18:00 – 今日 04:00（北京时间），仅含服务端已确认的睡前拉伸与有效助眠播放。',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  height: 1.4,
                                  color: subInk,
                                ),
                              ),
                              const SizedBox(height: 10),
                              if (hasNightFacts)
                                Wrap(
                                  spacing: 12,
                                  runSpacing: 6,
                                  children: [
                                    if ((summary?.nightStretchSeconds ?? 0) > 0)
                                      Text(
                                        '睡前拉伸 ${summary!.nightStretchMinutes} 分钟',
                                        style: TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w700,
                                          color: useNight
                                              ? const Color(0xFF5BDFB3)
                                              : tokens.mintText,
                                        ),
                                      ),
                                    if ((summary?.nightSleepSeconds ?? 0) > 0)
                                      Text(
                                        '助眠听雨 ${summary!.nightSleepMinutes} 分钟',
                                        style: TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w700,
                                          color: useNight
                                              ? const Color(0xFFB497FF)
                                              : tokens.lavenderText,
                                        ),
                                      ),
                                  ],
                                )
                              else
                                Text(
                                  '昨晚暂无已确认的睡前拉伸或助眠听雨记录。',
                                  style: TextStyle(fontSize: 12.5, color: subInk),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 13,
                          ),
                          decoration: BoxDecoration(
                            gradient: useNight
                                ? const LinearGradient(
                                    colors: <Color>[
                                      Color(0xFF332939),
                                      Color(0xFF161C33),
                                    ],
                                  )
                                : const LinearGradient(
                                    colors: <Color>[
                                      Color(0xFFFFF8E8),
                                      Color(0xFFF3ECFF),
                                    ],
                                  ),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: useNight
                                  ? const Color(0x72FFD280)
                                  : const Color(0x55F4C66C),
                            ),
                          ),
                          child: Row(
                            children: [
                              MochiIcon(
                                MochiIconName.stars,
                                size: 24,
                                inkColor: useNight
                                    ? const Color(0xFFFFCD6A)
                                    : const Color(0xFF9C5306),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '煤球晚安小记',
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                        color: useNight
                                            ? const Color(0xFFFFCD6A)
                                            : const Color(0xFF9C5306),
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '睡前放慢节奏，不必给自己打分。',
                                      style: TextStyle(fontSize: 12, color: subInk),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        MochiGoldPillButton(
                          label: '返回',
                          expand: true,
                          height: 46,
                          outlined: true,
                          onTap: widget.onBack,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _RecentDayChipRow extends StatelessWidget {
  const _RecentDayChipRow({
    required this.points,
    required this.selectedDayKey,
    required this.useNight,
    required this.onSelectDay,
  });

  final List<JournalSevenDayPoint> points;
  final String selectedDayKey;
  final bool useNight;
  final ValueChanged<String> onSelectDay;

  @override
  Widget build(BuildContext context) {
    final tokens = MochiThemeTokens.of(context);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final point in points) ...[
            ChoiceChip(
              key: Key('journal_day_chip_${point.dayKey}'),
              selected: selectedDayKey == point.dayKey,
              onSelected: (_) => onSelectDay(point.dayKey),
              label: Text(
                point.isToday
                    ? '今天'
                    : '${BeijingDateTime.dayNumberFromDayKey(point.dayKey)}日',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: selectedDayKey == point.dayKey
                      ? (useNight ? const Color(0xFF2B1C0B) : tokens.amberText)
                      : (useNight ? const Color(0xFFD5DDF2) : tokens.textSecondary),
                ),
              ),
              selectedColor:
                  useNight ? const Color(0xFFFFCE7B) : tokens.amberSoft,
              backgroundColor:
                  useNight ? const Color(0x55222C4A) : Colors.white,
            ),
            const SizedBox(width: 6),
          ],
        ],
      ),
    );
  }
}

class _MoodSelectorRow extends StatelessWidget {
  const _MoodSelectorRow({
    required this.selectedMood,
    required this.useNight,
    required this.enabled,
    required this.onSelect,
  });

  final JournalMood? selectedMood;
  final bool useNight;
  final bool enabled;
  final ValueChanged<JournalMood> onSelect;

  @override
  Widget build(BuildContext context) {
    final tokens = MochiThemeTokens.of(context);
    final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
    const entries = <(JournalMood, MochiFaceMood)>[
      (JournalMood.good, MochiFaceMood.good),
      (JournalMood.fine, MochiFaceMood.fine),
      (JournalMood.poor, MochiFaceMood.poor),
    ];

    Widget buildButton(JournalMood mood, MochiFaceMood face) {
      final isSelected = selectedMood == mood;
      final accent = JournalSevenDayStrip.colorForMood(mood, useNight: useNight);
      return Material(
        color: isSelected
            ? accent.withValues(alpha: useNight ? 0.24 : 0.16)
            : (useNight ? const Color(0x6B384362) : const Color(0xFFF6F7F9)),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: isSelected
                ? accent
                : (useNight ? const Color(0x28AFC0EC) : tokens.dividerColor),
            width: isSelected ? 1.6 : 1.0,
          ),
        ),
        child: InkWell(
          key: Key('journal_mood_${mood.wireValue}'),
          onTap: enabled ? () => onSelect(mood) : null,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                MochiFacePortrait(face, width: 34),
                const SizedBox(height: 5),
                Text(
                  mood.label,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                    color: useNight
                        ? (isSelected ? Colors.white : const Color(0xFFC8D1E9))
                        : tokens.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 250 || textScale > 1.3) {
          return Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              for (final e in entries)
                SizedBox(
                  width: 96,
                  child: buildButton(e.$1, e.$2),
                ),
            ],
          );
        }
        return Row(
          children: [
            for (int i = 0; i < entries.length; i++) ...[
              Expanded(child: buildButton(entries[i].$1, entries[i].$2)),
              if (i < entries.length - 1) const SizedBox(width: 9),
            ],
          ],
        );
      },
    );
  }
}

class _MoodLegendRow extends StatelessWidget {
  const _MoodLegendRow({required this.useNight});

  final bool useNight;

  @override
  Widget build(BuildContext context) {
    final tokens = MochiThemeTokens.of(context);
    final subInk = useNight ? const Color(0xFFB5C1DB) : tokens.textSecondary;
    return Wrap(
      spacing: 12,
      runSpacing: 4,
      alignment: WrapAlignment.center,
      children: [
        for (final mood in const <JournalMood>[
          JournalMood.good,
          JournalMood.fine,
          JournalMood.poor,
        ])
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: JournalSevenDayStrip.colorForMood(
                    mood,
                    useNight: useNight,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Text(
                mood.label,
                style: TextStyle(fontSize: 11, color: subInk),
              ),
            ],
          ),
      ],
    );
  }
}

class _BedDurationBars extends StatelessWidget {
  const _BedDurationBars({
    required this.points,
    required this.useNight,
  });

  final List<JournalSevenDayPoint> points;
  final bool useNight;

  @override
  Widget build(BuildContext context) {
    final tokens = MochiThemeTokens.of(context);
    final maxMin = points
        .map((p) => p.bedDurationMin ?? 0)
        .fold<int>(480, (prev, cur) => cur > prev ? cur : prev);

    return SizedBox(
      height: 72,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final point in points)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (point.bedDurationMin != null) ...[
                      Text(
                        '${(point.bedDurationMin! / 60).toStringAsFixed(1)}h',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 9.5,
                          color: useNight
                              ? const Color(0xFFB5C1DB)
                              : tokens.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Container(
                        key: Key('journal_duration_bar_${point.dayKey}'),
                        height: ((point.bedDurationMin! / maxMin) * 34)
                            .clamp(6.0, 34.0),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(5),
                          gradient: LinearGradient(
                            begin: Alignment.bottomCenter,
                            end: Alignment.topCenter,
                            colors: useNight
                                ? const <Color>[
                                    Color(0xFF6B53B8),
                                    Color(0xFFB497FF),
                                  ]
                                : const <Color>[
                                    Color(0xFF7C3AED),
                                    Color(0xFFA78BFA),
                                  ],
                          ),
                        ),
                      ),
                    ] else
                      // Missing times strictly render NO bar (never a 0-height bar).
                      SizedBox(
                        key: Key('journal_duration_empty_${point.dayKey}'),
                        height: 14,
                        child: Center(
                          child: Text(
                            '—',
                            style: TextStyle(
                              fontSize: 11,
                              color: useNight
                                  ? const Color(0x558E9EC2)
                                  : tokens.textTertiary,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

enum _BannerTone { info, warning, error }

class _JournalNoticeBanner extends StatelessWidget {
  const _JournalNoticeBanner({
    super.key,
    required this.message,
    required this.tone,
    required this.useNight,
    this.actionLabel,
    this.onAction,
  });

  final String message;
  final _BannerTone tone;
  final bool useNight;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final bg = switch (tone) {
      _BannerTone.error =>
        useNight ? const Color(0x36F87171) : const Color(0xFFFEE2E2),
      _BannerTone.warning =>
        useNight ? const Color(0x33FBBF24) : const Color(0xFFFEF3C7),
      _BannerTone.info =>
        useNight ? const Color(0x2860A5FA) : const Color(0xFFDBEAFE),
    };
    final ink = switch (tone) {
      _BannerTone.error =>
        useNight ? const Color(0xFFFCA5A5) : const Color(0xFF991B1B),
      _BannerTone.warning =>
        useNight ? const Color(0xFFFDE68A) : const Color(0xFF92400E),
      _BannerTone.info =>
        useNight ? const Color(0xFFBFDBFE) : const Color(0xFF1E40AF),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 4,
        children: [
          Text(
            message,
            style: TextStyle(fontSize: 12.2, height: 1.45, color: ink),
          ),
          if (actionLabel != null && onAction != null)
            TextButton(
              onPressed: onAction,
              child: Text(actionLabel!),
            ),
        ],
      ),
    );
  }
}

class _JournalConflictCard extends StatelessWidget {
  const _JournalConflictCard({
    required this.conflict,
    required this.useNight,
    required this.busy,
    required this.onUseServerLatest,
    this.onRetryOverwrite,
  });

  final JournalConflictState conflict;
  final bool useNight;
  final bool busy;
  final VoidCallback onUseServerLatest;
  final VoidCallback? onRetryOverwrite;

  @override
  Widget build(BuildContext context) {
    final server = conflict.currentServerRecord ?? conflict.targetServerRecord;
    return MochiCard(
      key: const Key('journal_conflict_card'),
      glassNight: useNight,
      forceDark: useNight,
      borderColor: const Color(0x88F87171),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            conflict.kind == JournalConflictKind.targetDayOccupied
                ? '目标日期已有晨记'
                : (conflict.kind == JournalConflictKind.recordDeleted
                    ? '晨记已被删除'
                    : '发现版本冲突 · 草稿已保留'),
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: useNight ? const Color(0xFFFCA5A5) : const Color(0xFF991B1B),
            ),
          ),
          const SizedBox(height: 5),
          Text(
            conflict.message,
            style: TextStyle(
              fontSize: 12.5,
              height: 1.45,
              color: useNight ? const Color(0xFFE0E5FA) : const Color(0xFF374151),
            ),
          ),
          if (server != null) ...[
            const SizedBox(height: 6),
            Text(
              '服务端最新：${BeijingDateTime.dateLabelFromDayKey(server.wakeDay)} · ${server.moodLabel}'
              '${server.bedDurationMin != null ? ' · 卧床 ${formatJournalBedDurationChinese(server.bedDurationMin!)}' : ''}'
              '（v${server.version}）',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: useNight ? const Color(0xFFFFCE7B) : const Color(0xFF92400E),
              ),
            ),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              OutlinedButton(
                key: const Key('journal_conflict_use_server_btn'),
                onPressed: busy ? null : onUseServerLatest,
                child: const Text('刷新采用最新'),
              ),
              if (onRetryOverwrite != null)
                FilledButton(
                  key: const Key('journal_conflict_retry_btn'),
                  onPressed: busy ? null : onRetryOverwrite,
                  child: Text(
                    conflict.targetWakeDay == null
                        ? '保留草稿并重试提交'
                        : '重试移动到${BeijingDateTime.dateLabelFromDayKey(conflict.targetWakeDay!)}',
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
