import 'package:material_ui/material_ui.dart';

import '../../core/auth/auth_controller.dart';
import '../../core/theme/mochi_theme.dart';
import '../../core/theme/theme_controller.dart';
import '../../core/time/beijing_clock.dart';
import '../../core/widgets/mochi_icons.dart';
import '../../core/widgets/mochi_surfaces.dart';
import '../theme/theme_mode_sheet.dart';

/// Account deletion progress screen using ONLY the single-use scoped `statusToken`
/// returned by `POST /api/v1/account/deletion-requests` (D6, Q02, E06).
class DeletionStatusPage extends StatefulWidget {
  const DeletionStatusPage({
    super.key,
    required this.authController,
    required this.themeController,
    required this.onBack,
  });

  final AuthController authController;
  final ThemeController themeController;
  final VoidCallback onBack;

  @override
  State<DeletionStatusPage> createState() => _DeletionStatusPageState();
}

class _DeletionStatusPageState extends State<DeletionStatusPage> {
  String? _feedbackMessage;
  bool _feedbackIsError = false;

  String _formatBeijingTimestamp(int ms) {
    if (ms <= 0) {
      return '—';
    }
    final bjt = BeijingDateTime.fromUtc(
      DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true),
    );
    final hh = bjt.hour.toString().padLeft(2, '0');
    final mm = bjt.minute.toString().padLeft(2, '0');
    return '${bjt.dayKey} $hh:$mm（北京时间）';
  }

  String _statusLabel(String raw) {
    switch (raw) {
      case 'pending':
        return '已受理 · 待处理';
      case 'processing':
        return '正在清理数据';
      case 'completed':
        return '已完成注销';
      default:
        return raw;
    }
  }

  Future<void> _refreshStatus() async {
    final outcome = await widget.authController.refreshDeletionStatus();
    if (!mounted) return;
    setState(() {
      _feedbackMessage = outcome.message ?? (outcome.ok ? '已更新注销进度。' : '查询失败');
      _feedbackIsError = !outcome.ok;
    });
  }

  Future<void> _clearAndReturnGuest() async {
    await widget.authController.clearLocalDeletionRecord();
    if (!mounted) return;
    widget.onBack();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge(<Listenable>[
        widget.authController,
        widget.themeController,
      ]),
      builder: (context, _) {
        final tokens = MochiThemeTokens.of(context);
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final record = widget.authController.deletionRecord;
        final busy = widget.authController.isBusy;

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
                '账号注销进度',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: tokens.textPrimary,
                ),
              ),
              actions: [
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
                      if (_feedbackMessage != null) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 13,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: _feedbackIsError
                                ? (isDark
                                    ? const Color(0x36F87171)
                                    : const Color(0xFFFEE2E2))
                                : (isDark
                                    ? const Color(0x2834D399)
                                    : const Color(0xFFDCFCE7)),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text(
                            _feedbackMessage!,
                            style: TextStyle(
                              fontSize: 12.5,
                              height: 1.4,
                              color: _feedbackIsError
                                  ? (isDark
                                      ? const Color(0xFFFCA5A5)
                                      : const Color(0xFF991B1B))
                                  : (isDark
                                      ? const Color(0xFF86EFAC)
                                      : const Color(0xFF166534)),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                      if (record == null)
                        MochiCard(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                '本机暂无进行中的注销单',
                                style: TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w800,
                                  color: tokens.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                '当前已处于干净的游客体验模式。',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: tokens.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 14),
                              MochiGoldPillButton(
                                label: '返回我的',
                                expand: true,
                                height: 44,
                                onTap: widget.onBack,
                              ),
                            ],
                          ),
                        )
                      else ...[
                        MochiWarmCard(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _statusLabel(record.status),
                                key: const Key('deletion_status_headline'),
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  color: tokens.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 8),
                              _InfoLine(
                                label: '注销申请单号',
                                value: record.deletionRequestId,
                              ),
                              const SizedBox(height: 6),
                              _InfoLine(
                                label: '提交时间',
                                value: _formatBeijingTimestamp(
                                  record.requestedAtMs,
                                ),
                              ),
                              const SizedBox(height: 6),
                              _InfoLine(
                                label: '承诺完成截止（SLA）',
                                value: _formatBeijingTimestamp(
                                  record.slaDeadlineAtMs,
                                ),
                              ),
                              if (record.completedAtMs != null) ...[
                                const SizedBox(height: 6),
                                _InfoLine(
                                  label: '实际完成时间',
                                  value: _formatBeijingTimestamp(
                                    record.completedAtMs!,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        MochiCard(
                          padding: const EdgeInsets.all(15),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                '安全与隔离说明',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: tokens.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                '原登录令牌及本机账号缓存已全部清除，本页仅凭单次下发的受限状态凭据查询该注销单进度，无法读写业务数据；设备级主题偏好已完整保留。',
                                style: TextStyle(
                                  fontSize: 12,
                                  height: 1.45,
                                  color: tokens.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 14),
                              MochiGoldPillButton(
                                key: const Key('deletion_refresh_btn'),
                                label: busy ? '查询中…' : '刷新注销进度',
                                expand: true,
                                height: 46,
                                onTap: busy ? () {} : _refreshStatus,
                              ),
                              const SizedBox(height: 10),
                              MochiGoldPillButton(
                                key: const Key('deletion_clear_local_btn'),
                                label: '清除本机注销单并返回游客模式',
                                expand: true,
                                height: 44,
                                outlined: true,
                                onTap: busy ? () {} : _clearAndReturnGuest,
                              ),
                            ],
                          ),
                        ),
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
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final tokens = MochiThemeTokens.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 11.5, color: tokens.textTertiary),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: tokens.textPrimary,
          ),
        ),
      ],
    );
  }
}
