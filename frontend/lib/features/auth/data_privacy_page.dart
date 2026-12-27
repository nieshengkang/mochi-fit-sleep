import 'package:material_ui/material_ui.dart';

import '../../core/auth/auth_controller.dart';
import '../../core/journal/journal_controller.dart';
import '../../core/sync/records_sync_controller.dart';
import '../../core/theme/mochi_theme.dart';
import '../../core/theme/theme_controller.dart';
import '../../core/widgets/mochi_icons.dart';
import '../../core/widgets/mochi_surfaces.dart';
import '../theme/theme_mode_sheet.dart';

/// 05 -> Data & Privacy screen implementing G0 §2.4 four-layer independent
/// authorization and `GET /api/v1/me` + `PUT /api/v1/me/consent` (A04, E04).
class DataPrivacyPage extends StatefulWidget {
  const DataPrivacyPage({
    super.key,
    required this.authController,
    required this.themeController,
    required this.onBack,
    required this.onOpenLogin,
    this.syncController,
    this.journalController,
  });

  final AuthController authController;
  final ThemeController themeController;
  final VoidCallback onBack;
  final VoidCallback onOpenLogin;
  final RecordsSyncController? syncController;
  final JournalController? journalController;

  @override
  State<DataPrivacyPage> createState() => _DataPrivacyPageState();
}

class _DataPrivacyPageState extends State<DataPrivacyPage> {
  String? _feedbackMessage;
  bool _feedbackIsError = false;

  Future<void> _toggleSaveConsent(bool nextValue) async {
    final sync = widget.syncController;
    if (!nextValue && sync != null) {
      final pendingCount =
          sync.totalPendingCount + (widget.journalController?.pendingCount ?? 0);
      if (pendingCount > 0 && !sync.revocationFrozen) {
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('关闭个人记录保存？'),
            content: Text(
              '当前有 $pendingCount 条待同步记录将被丢弃，且立即停止后续写入；'
              '已确认保存的历史记录与已获权益不会丢失，仍可查看与删除。',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text('继续开启'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: const Text('关闭并丢弃待同步'),
              ),
            ],
          ),
        );
        if (confirmed != true) return;
      }
      final outcome = await sync.revokeSaveConsentWithFreeze();
      if (!mounted) return;
      setState(() {
        _feedbackMessage = outcome.message ??
            (outcome.ok ? '已关闭个人记录保存。' : '撤回保存授权失败，队列已冻结，请重试撤回。');
        _feedbackIsError = !outcome.ok;
      });
      return;
    }

    final outcome = await widget.authController.updateSaveConsent(
      saveEnabled: nextValue,
    );
    if (!mounted) return;
    setState(() {
      _feedbackMessage = outcome.message ?? (outcome.ok ? '授权已更新。' : '授权更新失败。');
      _feedbackIsError = !outcome.ok;
    });
  }

  Future<void> _retryRevoke() async {
    final sync = widget.syncController;
    if (sync == null) return;
    final outcome = await sync.revokeSaveConsentWithFreeze();
    if (!mounted) return;
    setState(() {
      _feedbackMessage = outcome.message ??
          (outcome.ok ? '已关闭个人记录保存并清空待同步队列。' : '撤回仍未完成，请稍后重试撤回。');
      _feedbackIsError = !outcome.ok;
    });
  }

  Future<void> _refreshSnapshot() async {
    final outcome = await widget.authController.refreshMe();
    if (!mounted) return;
    setState(() {
      _feedbackMessage = outcome.message ?? (outcome.ok ? '已同步最新服务端授权状态。' : '同步失败。');
      _feedbackIsError = !outcome.ok;
    });
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge(<Listenable>[
        widget.authController,
        widget.themeController,
        ?widget.syncController,
        ?widget.journalController,
      ]),
      builder: (context, _) {
        final tokens = MochiThemeTokens.of(context);
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final auth = widget.authController.state;
        final busy = widget.authController.isBusy;
        final frozen = widget.syncController?.revocationFrozen ?? false;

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
                '数据与隐私',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: tokens.textPrimary,
                ),
              ),
              actions: [
                if (auth.isLoggedIn)
                  TextButton(
                    onPressed: busy ? null : _refreshSnapshot,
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
                      MochiWarmCard(
                        padding: const EdgeInsets.all(15),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '个人记录保存授权',
                                        style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w800,
                                          color: tokens.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        auth.isLoggedIn
                                            ? '状态：${auth.saveEnabled ? '已开启' : '已关闭'} · 授权版本 v${auth.consentVersion} · 协议 ${auth.policyVersion}'
                                            : '当前为游客模式，新账号默认关闭个人记录保存。',
                                        style: TextStyle(
                                          fontSize: 12,
                                          height: 1.4,
                                          color: tokens.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Switch(
                                  key: const Key('privacy_save_consent_switch'),
                                  value: auth.isLoggedIn && auth.saveEnabled,
                                  onChanged: (!auth.isLoggedIn || busy || frozen)
                                      ? null
                                      : _toggleSaveConsent,
                                ),
                              ],
                            ),
                            if (frozen) ...[
                              const SizedBox(height: 10),
                              MochiGoldPillButton(
                                key: const Key('privacy_retry_revoke_btn'),
                                label: busy ? '正在重试撤回…' : '重试撤回保存授权',
                                expand: true,
                                height: 42,
                                onTap: busy ? null : _retryRevoke,
                              ),
                              const SizedBox(height: 6),
                              Text(
                                '撤回授权未完成，待同步队列已冻结，暂停上传任何业务记录。',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: isDark
                                      ? const Color(0xFFFCA5A5)
                                      : const Color(0xFF991B1B),
                                ),
                              ),
                            ],
                            const SizedBox(height: 10),
                            Text(
                              '• 开启后仅同步之后新产生的有效运动（≥ 300 秒）、助眠与晨记，绝不追溯上传历史游客体验数据。\n'
                              '• 关闭后立即停止本机崩溃恢复快照写入与后续上传；已确认保存的历史记录不会自动清空，可在记录页逐条删除或申请注销账号。',
                              style: TextStyle(
                                fontSize: 12,
                                height: 1.5,
                                color: isDark
                                    ? const Color(0xFFC7CEE4)
                                    : tokens.textSecondary,
                              ),
                            ),
                            if (!auth.isLoggedIn) ...[
                              const SizedBox(height: 12),
                              MochiGoldPillButton(
                                key: const Key('privacy_login_cta_btn'),
                                label: '登录后管理保存授权',
                                expand: true,
                                height: 44,
                                onTap: widget.onOpenLogin,
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      MochiCard(
                        padding: const EdgeInsets.all(15),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '四层独立授权边界',
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w800,
                                color: tokens.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 10),
                            _PermissionLayerRow(
                              title: '1. 账号登录',
                              status: auth.isLoggedIn
                                  ? '已登录（${auth.maskedAccountId}）'
                                  : '游客模式',
                              description: '仅用于识别跨会话身份，登录本身不代表同意保存运动/睡眠记录。',
                            ),
                            Divider(height: 18, color: tokens.dividerColor),
                            _PermissionLayerRow(
                              title: '2. 个人记录保存',
                              status: auth.isLoggedIn
                                  ? (auth.saveEnabled ? '已开启' : '默认关闭')
                                  : '未登录关闭',
                              description: '控制运动打卡、助眠回顾与晨记的持久化与恢复快照写入。',
                            ),
                            Divider(height: 18, color: tokens.dividerColor),
                            _PermissionLayerRow(
                              title: '3. 煤球装扮保存',
                              status: auth.isLoggedIn ? '独立校验归属' : '游客试穿不保存',
                              description: '仅校验登录态与装扮归属权（奖杯需首次满 300 秒确认授奖），不依赖记录保存开关。',
                            ),
                            Divider(height: 18, color: tokens.dividerColor),
                            const _PermissionLayerRow(
                              title: '4. 手环连接与指标读取',
                              status: '默认关闭（未启用）',
                              description: '当前正式发布包不含蓝牙、定位或健康平台读取能力，纯计时模式随时可用。',
                            ),
                          ],
                        ),
                      ),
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

class _PermissionLayerRow extends StatelessWidget {
  const _PermissionLayerRow({
    required this.title,
    required this.status,
    required this.description,
  });

  final String title;
  final String status;
  final String description;

  @override
  Widget build(BuildContext context) {
    final tokens = MochiThemeTokens.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              title,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: tokens.textPrimary,
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: tokens.cardMutedBackground,
                borderRadius: BorderRadius.circular(99),
              ),
              child: Text(
                status,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: tokens.textSecondary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          description,
          style: TextStyle(
            fontSize: 12,
            height: 1.45,
            color: tokens.textSecondary,
          ),
        ),
      ],
    );
  }
}
