import 'package:material_ui/material_ui.dart';

import '../../core/auth/auth_controller.dart';
import '../../core/theme/mochi_theme.dart';
import '../../core/theme/theme_controller.dart';
import '../../core/widgets/mochi_icons.dart';
import '../../core/widgets/mochi_surfaces.dart';
import '../theme/theme_mode_sheet.dart';

/// Account & Security screen (`05 -> 账号与安全`):
/// - Account identity overview & `/api/v1/me` refresh
/// - Optional recovery email bind + verify
/// - Password change (revokes all sessions & clears caches/audio)
/// - Idempotent logout & `DELETE`-confirmed account deletion submission.
class AccountSecurityPage extends StatefulWidget {
  const AccountSecurityPage({
    super.key,
    required this.authController,
    required this.themeController,
    required this.onBack,
    required this.onOpenLogin,
    required this.onOpenDataPrivacy,
    required this.onOpenDeletionStatus,
  });

  final AuthController authController;
  final ThemeController themeController;
  final VoidCallback onBack;
  final VoidCallback onOpenLogin;
  final VoidCallback onOpenDataPrivacy;
  final VoidCallback onOpenDeletionStatus;

  @override
  State<AccountSecurityPage> createState() => _AccountSecurityPageState();
}

class _AccountSecurityPageState extends State<AccountSecurityPage> {
  final TextEditingController _emailCtrl = TextEditingController();
  final TextEditingController _verifyTokenCtrl = TextEditingController();
  final TextEditingController _currentPwdCtrl = TextEditingController();
  final TextEditingController _newPwdCtrl = TextEditingController();
  final TextEditingController _confirmPwdCtrl = TextEditingController();

  String? _feedbackMessage;
  bool _feedbackIsError = false;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _verifyTokenCtrl.dispose();
    _currentPwdCtrl.dispose();
    _newPwdCtrl.dispose();
    _confirmPwdCtrl.dispose();
    super.dispose();
  }

  void _setFeedback(String message, {required bool isError}) {
    if (!mounted) return;
    setState(() {
      _feedbackMessage = message;
      _feedbackIsError = isError;
    });
  }

  Future<void> _refreshMe() async {
    final outcome = await widget.authController.refreshMe();
    if (!mounted) return;
    _setFeedback(
      outcome.message ?? (outcome.ok ? '已同步最新账号与授权状态。' : '同步失败'),
      isError: !outcome.ok,
    );
  }

  Future<void> _submitEmailBind() async {
    final outcome = await widget.authController.requestEmailBind(
      email: _emailCtrl.text,
    );
    if (!mounted) return;
    _setFeedback(
      outcome.message ?? (outcome.ok ? '验证邮件已发送。' : '邮箱绑定失败'),
      isError: !outcome.ok,
    );
  }

  Future<void> _submitEmailVerify() async {
    final outcome = await widget.authController.verifyBoundEmail(
      verifyToken: _verifyTokenCtrl.text,
    );
    if (!mounted) return;
    if (outcome.ok) {
      _verifyTokenCtrl.clear();
    }
    _setFeedback(
      outcome.message ?? (outcome.ok ? '邮箱验证成功。' : '邮箱验证失败'),
      isError: !outcome.ok,
    );
  }

  Future<void> _submitChangePassword() async {
    if (_newPwdCtrl.text != _confirmPwdCtrl.text) {
      _setFeedback('两次输入的新密码不一致，请核对。', isError: true);
      return;
    }
    final outcome = await widget.authController.changePassword(
      currentPassword: _currentPwdCtrl.text,
      newPassword: _newPwdCtrl.text,
    );
    if (!mounted) return;
    if (outcome.ok) {
      _currentPwdCtrl.clear();
      _newPwdCtrl.clear();
      _confirmPwdCtrl.clear();
    }
    _setFeedback(
      outcome.message ?? (outcome.ok ? '密码已修改，请重新登录。' : '修改密码失败'),
      isError: !outcome.ok,
    );
  }

  Future<void> _confirmLogout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('确认退出登录？'),
        content: const Text(
          '退出后将立即停止当前助眠音频、清理本机账号缓存并回到游客模式；设备外观主题偏好会被保留，已确认的服务端历史不会被删除。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('确认退出'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) {
      return;
    }
    final outcome = await widget.authController.logout();
    if (!mounted) return;
    _setFeedback(
      outcome.message ?? (outcome.ok ? '已退出登录。' : '退出登录失败'),
      isError: !outcome.ok,
    );
  }

  Future<void> _openDeletionDialog() async {
    final submitted = await showDialog<String>(
      context: context,
      builder: (_) => _DeletionConfirmDialog(
        policyVersion: widget.authController.activePolicyVersion,
      ),
    );
    if (submitted == null || !mounted) {
      return;
    }
    final outcome = await widget.authController.submitAccountDeletion(
      confirmText: submitted,
    );
    if (!mounted) return;
    if (outcome.ok) {
      widget.onOpenDeletionStatus();
    } else {
      _setFeedback(outcome.message ?? '注销申请失败', isError: true);
    }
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
        final auth = widget.authController.state;
        final busy = widget.authController.isBusy;
        final deletion = widget.authController.deletionRecord;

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
                '账号与安全',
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
                      if (deletion != null) ...[
                        MochiWarmCard(
                          padding: const EdgeInsets.all(15),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                '有进行中的账号注销申请',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  color: tokens.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '单号：${deletion.deletionRequestId} · 当前状态：${deletion.status}',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: tokens.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 10),
                              MochiGoldPillButton(
                                label: '查看注销进度',
                                expand: true,
                                height: 42,
                                onTap: widget.onOpenDeletionStatus,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                      if (!auth.isLoggedIn) ...[
                        MochiCard(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                '当前为游客体验模式',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: tokens.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                '你可以继续以游客身份体验全部运动计时与助眠雨声，或登录账号后管理安全设置与数据保存授权。',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  height: 1.45,
                                  color: tokens.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 14),
                              MochiGoldPillButton(
                                key: const Key('security_go_login_btn'),
                                label: '前往登录 / 注册',
                                expand: true,
                                height: 46,
                                onTap: widget.onOpenLogin,
                              ),
                              const SizedBox(height: 10),
                              MochiGoldPillButton(
                                label: '查看数据与隐私授权说明',
                                expand: true,
                                height: 42,
                                outlined: true,
                                onTap: widget.onOpenDataPrivacy,
                              ),
                            ],
                          ),
                        ),
                      ] else ...[
                        MochiWarmCard(
                          padding: const EdgeInsets.all(15),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          auth.displayTitle,
                                          style: TextStyle(
                                            fontSize: 17,
                                            fontWeight: FontWeight.w800,
                                            color: tokens.textPrimary,
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          '账号标识：${auth.maskedAccountId} · 状态：${auth.accountStatus}',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: tokens.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  TextButton(
                                    onPressed: busy ? null : _refreshMe,
                                    child: const Text('刷新'),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                '个人记录保存：${auth.saveEnabled ? '已开启' : '已关闭（默认）'} · 授权版本 v${auth.consentVersion}',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: auth.saveEnabled
                                      ? tokens.mintText
                                      : tokens.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 10),
                              MochiGoldPillButton(
                                label: '管理数据与隐私授权',
                                expand: true,
                                height: 40,
                                outlined: true,
                                onTap: widget.onOpenDataPrivacy,
                              ),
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
                                '恢复邮箱（可选，用于找回密码）',
                                style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                  color: tokens.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                auth.boundEmailHint != null
                                    ? '当前记录邮箱：${auth.boundEmailHint}（${auth.emailVerified ? '已验证' : '待验证'}）'
                                    : '未绑定邮箱不影响正常使用；验证后可用于密码找回。',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: tokens.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 10),
                              TextField(
                                key: const Key('security_email_field'),
                                controller: _emailCtrl,
                                enabled: !busy,
                                keyboardType: TextInputType.emailAddress,
                                decoration: const InputDecoration(
                                  labelText: '恢复邮箱地址',
                                  border: OutlineInputBorder(),
                                ),
                              ),
                              const SizedBox(height: 10),
                              MochiGoldPillButton(
                                key: const Key('security_email_bind_btn'),
                                label: busy ? '处理中…' : '发送邮箱验证令牌',
                                expand: true,
                                height: 42,
                                outlined: true,
                                onTap: busy ? () {} : _submitEmailBind,
                              ),
                              const SizedBox(height: 12),
                              TextField(
                                key: const Key('security_email_verify_token_field'),
                                controller: _verifyTokenCtrl,
                                enabled: !busy,
                                decoration: const InputDecoration(
                                  labelText: '输入一次性验证令牌',
                                  border: OutlineInputBorder(),
                                ),
                              ),
                              const SizedBox(height: 10),
                              MochiGoldPillButton(
                                key: const Key('security_email_verify_btn'),
                                label: busy ? '校验中…' : '完成邮箱验证',
                                expand: true,
                                height: 42,
                                onTap: busy ? () {} : _submitEmailVerify,
                              ),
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
                                '修改登录密码',
                                style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                  color: tokens.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '修改密码后将立即吊销全部设备的活跃会话，并停止正在播放的音频。',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: tokens.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 10),
                              TextField(
                                key: const Key('security_current_pwd_field'),
                                controller: _currentPwdCtrl,
                                enabled: !busy,
                                obscureText: true,
                                decoration: const InputDecoration(
                                  labelText: '当前密码',
                                  border: OutlineInputBorder(),
                                ),
                              ),
                              const SizedBox(height: 10),
                              TextField(
                                key: const Key('security_new_pwd_field'),
                                controller: _newPwdCtrl,
                                enabled: !busy,
                                obscureText: true,
                                decoration: const InputDecoration(
                                  labelText: '新密码（8～128 位）',
                                  border: OutlineInputBorder(),
                                ),
                              ),
                              const SizedBox(height: 10),
                              TextField(
                                key: const Key('security_confirm_pwd_field'),
                                controller: _confirmPwdCtrl,
                                enabled: !busy,
                                obscureText: true,
                                decoration: const InputDecoration(
                                  labelText: '再次输入新密码',
                                  border: OutlineInputBorder(),
                                ),
                              ),
                              const SizedBox(height: 12),
                              MochiGoldPillButton(
                                key: const Key('security_change_pwd_btn'),
                                label: busy ? '提交中…' : '确认修改密码',
                                expand: true,
                                height: 44,
                                outlined: true,
                                onTap: busy ? () {} : _submitChangePassword,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        MochiCard(
                          padding: const EdgeInsets.all(15),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              MochiGoldPillButton(
                                key: const Key('security_logout_btn'),
                                label: busy ? '处理中…' : '退出登录',
                                expand: true,
                                height: 46,
                                secondaryDark: true,
                                onTap: busy ? () {} : _confirmLogout,
                              ),
                              const SizedBox(height: 10),
                              OutlinedButton(
                                key: const Key('security_delete_account_btn'),
                                onPressed: busy ? null : _openDeletionDialog,
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size.fromHeight(44),
                                  foregroundColor: isDark
                                      ? const Color(0xFFFCA5A5)
                                      : const Color(0xFFB91C1C),
                                  side: BorderSide(
                                    color: isDark
                                        ? const Color(0x66F87171)
                                        : const Color(0x66DC2626),
                                  ),
                                ),
                                child: const Text('申请注销账号'),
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

class _DeletionConfirmDialog extends StatefulWidget {
  const _DeletionConfirmDialog({required this.policyVersion});

  final String policyVersion;

  @override
  State<_DeletionConfirmDialog> createState() => _DeletionConfirmDialogState();
}

class _DeletionConfirmDialogState extends State<_DeletionConfirmDialog> {
  final TextEditingController _confirmCtrl = TextEditingController();

  @override
  void dispose() {
    _confirmCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('申请注销账号'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '提交注销后，账号将进入不可逆的注销处理流程（默认 15 个工作日 SLA，协议版本 ${widget.policyVersion}），所有设备会话将立即失效并停止音频。',
              style: const TextStyle(fontSize: 13, height: 1.45),
            ),
            const SizedBox(height: 12),
            const Text(
              '请输入确认词 DELETE 以继续：',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            TextField(
              key: const Key('deletion_confirm_input'),
              controller: _confirmCtrl,
              autofocus: true,
              decoration: const InputDecoration(
                hintText: '输入 DELETE',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        FilledButton(
          key: const Key('deletion_submit_confirm_btn'),
          onPressed: () => Navigator.of(context).pop(_confirmCtrl.text),
          child: const Text('确认注销'),
        ),
      ],
    );
  }
}
