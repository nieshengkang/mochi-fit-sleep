import 'package:material_ui/material_ui.dart';

import '../../core/auth/auth_controller.dart';
import '../../core/theme/mochi_theme.dart';
import '../../core/theme/theme_controller.dart';
import '../../core/time/beijing_clock.dart';
import '../../core/widgets/mochi_asset_image.dart';
import '../../core/widgets/mochi_icons.dart';
import '../../core/widgets/mochi_surfaces.dart';
import '../theme/theme_mode_sheet.dart';

enum _AuthTabMode {
  login('密码登录'),
  register('账号注册'),
  reset('找回密码');

  const _AuthTabMode(this.label);
  final String label;
}

/// 01 Login / Register screen (A01, A02, G0 §2.2, CCR-20261220-APP-09).
/// Always cancelable back to the exact origin page without losing state.
class AuthEntryPage extends StatefulWidget {
  const AuthEntryPage({
    super.key,
    required this.authController,
    required this.themeController,
    required this.clock,
    required this.onCancel,
    required this.onAuthenticated,
    this.reasonMessage,
  });

  final AuthController authController;
  final ThemeController themeController;
  final AppClock clock;
  final VoidCallback onCancel;
  final VoidCallback onAuthenticated;
  final String? reasonMessage;

  @override
  State<AuthEntryPage> createState() => _AuthEntryPageState();
}

class _AuthEntryPageState extends State<AuthEntryPage> {
  _AuthTabMode _mode = _AuthTabMode.login;
  bool _agreedPolicy = false;
  String? _feedbackMessage;
  bool _feedbackIsError = false;
  String? _initialAccountId;
  bool _sawPendingWechat = false;
  bool _completedAuth = false;

  final TextEditingController _loginUserCtrl = TextEditingController();
  final TextEditingController _loginPassCtrl = TextEditingController();

  final TextEditingController _regUserCtrl = TextEditingController();
  final TextEditingController _regPassCtrl = TextEditingController();
  final TextEditingController _regConfirmCtrl = TextEditingController();

  final TextEditingController _resetEmailCtrl = TextEditingController();
  final TextEditingController _resetTokenCtrl = TextEditingController();
  final TextEditingController _resetNewPassCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _initialAccountId = widget.authController.state.accountId;
    _sawPendingWechat = widget.authController.pendingWechatChallenge != null;
    widget.authController.addListener(_handleAuthStateChange);
  }

  void _notifyAuthenticatedOnce() {
    if (_completedAuth || !mounted) return;
    _completedAuth = true;
    widget.onAuthenticated();
  }

  void _handleAuthStateChange() {
    if (widget.authController.pendingWechatChallenge != null) {
      _sawPendingWechat = true;
    }
    final auth = widget.authController.state;
    if (_sawPendingWechat &&
        !_completedAuth &&
        auth.isLoggedIn &&
        auth.accountId != _initialAccountId) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _notifyAuthenticatedOnce();
      });
    }
  }

  @override
  void dispose() {
    widget.authController.removeListener(_handleAuthStateChange);
    _loginUserCtrl.dispose();
    _loginPassCtrl.dispose();
    _regUserCtrl.dispose();
    _regPassCtrl.dispose();
    _regConfirmCtrl.dispose();
    _resetEmailCtrl.dispose();
    _resetTokenCtrl.dispose();
    _resetNewPassCtrl.dispose();
    super.dispose();
  }

  void _setFeedback(String message, {required bool isError}) {
    if (!mounted) return;
    setState(() {
      _feedbackMessage = message;
      _feedbackIsError = isError;
    });
  }

  Future<void> _submitPasswordLogin() async {
    final outcome = await widget.authController.loginWithPassword(
      username: _loginUserCtrl.text,
      password: _loginPassCtrl.text,
    );
    if (!mounted) return;
    if (outcome.ok) {
      _notifyAuthenticatedOnce();
    } else {
      _setFeedback(outcome.message ?? '登录失败', isError: true);
    }
  }

  Future<void> _submitPasswordRegister() async {
    if (!_agreedPolicy) {
      _setFeedback('请先阅读并勾选同意《用户协议与隐私政策》后再注册。', isError: true);
      return;
    }
    if (_regPassCtrl.text != _regConfirmCtrl.text) {
      _setFeedback('两次输入的密码不一致，请重新核对。', isError: true);
      return;
    }
    final outcome = await widget.authController.registerWithPassword(
      username: _regUserCtrl.text,
      password: _regPassCtrl.text,
    );
    if (!mounted) return;
    if (outcome.ok) {
      _notifyAuthenticatedOnce();
    } else {
      _setFeedback(outcome.message ?? '注册失败', isError: true);
    }
  }

  Future<void> _submitResetRequest() async {
    final outcome = await widget.authController.requestPasswordReset(
      email: _resetEmailCtrl.text,
    );
    if (!mounted) return;
    _setFeedback(
      outcome.message ?? (outcome.ok ? '重置请求已提交。' : '重置请求失败'),
      isError: !outcome.ok,
    );
  }

  Future<void> _submitResetConfirm() async {
    final outcome = await widget.authController.confirmPasswordReset(
      resetToken: _resetTokenCtrl.text,
      newPassword: _resetNewPassCtrl.text,
    );
    if (!mounted) return;
    if (outcome.ok) {
      setState(() {
        _mode = _AuthTabMode.login;
        _resetTokenCtrl.clear();
        _resetNewPassCtrl.clear();
        _feedbackMessage = outcome.message ?? '密码已重置，请使用新密码登录。';
        _feedbackIsError = false;
      });
    } else {
      _setFeedback(outcome.message ?? '密码重置失败', isError: true);
    }
  }

  Future<void> _startWechatLogin() async {
    if (!_agreedPolicy) {
      _setFeedback('使用微信快捷登录前，请先勾选同意《用户协议与隐私政策》。', isError: true);
      return;
    }
    final outcome = await widget.authController.startWechatChallenge();
    if (!mounted) return;
    _setFeedback(
      outcome.message ?? (outcome.ok ? '已发起微信确认' : '微信快捷登录暂不可用'),
      isError: !outcome.ok,
    );
  }

  Future<void> _cancelWechatChallenge() async {
    final outcome = await widget.authController.cancelPendingWechatChallenge();
    if (!mounted) return;
    _setFeedback(
      outcome.message ?? '已取消本次微信确认。',
      isError: !outcome.ok,
    );
  }

  Future<void> _startAppleLogin() async {
    if (!_agreedPolicy) {
      _setFeedback('使用通过 Apple 登录前，请先勾选同意《用户协议与隐私政策》。', isError: true);
      return;
    }
    final outcome = await widget.authController.loginWithApple();
    if (!mounted) return;
    if (outcome.ok) {
      _notifyAuthenticatedOnce();
    } else {
      _setFeedback(outcome.message ?? 'Apple 登录暂不可用', isError: true);
    }
  }

  void _showPolicyPreviewDialog() {
    showHonestBoundaryNotice(
      context,
      title: '用户协议与隐私政策（${widget.authController.activePolicyVersion}）',
      message:
          '当前为隔离测试占位版本（Q02 正式法务主体待定稿）。\n\n'
          '1. 账号登录与个人记录保存严格分离：新账号默认关闭个人记录保存（saveEnabled = false）。\n'
          '2. 开启保存后仅同步之后的新记录，绝不追溯上传历史游客体验数据。\n'
          '3. 可随时在「数据与隐私」撤回授权，或在「账号与安全」申请注销账号。',
    );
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
        final busy = widget.authController.isBusy;
        final pendingWechat = widget.authController.pendingWechatChallenge;

        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) {
              widget.onCancel();
            }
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
                onPressed: widget.onCancel,
                icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
              ),
              title: Text(
                '登录与注册',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: tokens.textPrimary,
                ),
              ),
              actions: [
                TextButton(
                  onPressed: widget.onCancel,
                  child: Text(
                    '暂不登录',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: tokens.textSecondary,
                    ),
                  ),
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
                  padding: const EdgeInsets.fromLTRB(17, 8, 17, 28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      MochiWarmCard(
                        padding: const EdgeInsets.all(15),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            const MochiGlowMascot(
                              'assets/images/ip_mood_greet.webp',
                              width: 58,
                              height: 58,
                              haloStrength: 0.85,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '煤球伴你轻运动、安心睡',
                                    style: TextStyle(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w800,
                                      color: tokens.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    widget.reasonMessage ??
                                        '不登录也能免费使用计时与听雨；登录后可自主决定是否开启个人记录保存。',
                                    style: TextStyle(
                                      fontSize: 12,
                                      height: 1.45,
                                      color: isDark
                                          ? const Color(0xFFC7CEE4)
                                          : tokens.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (_feedbackMessage != null) ...[
                        _FeedbackBanner(
                          message: _feedbackMessage!,
                          isError: _feedbackIsError,
                        ),
                        const SizedBox(height: 12),
                      ],
                      if (pendingWechat != null) ...[
                        _PendingWechatCard(
                          challengeId: pendingWechat.challengeId,
                          expiresAtMs: pendingWechat.expiresAtMs,
                          clock: widget.clock,
                          busy: busy,
                          onCancelChallenge: _cancelWechatChallenge,
                        ),
                        const SizedBox(height: 12),
                      ],
                      MochiCard(
                        padding: const EdgeInsets.all(15),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final tab in _AuthTabMode.values)
                                  ChoiceChip(
                                    label: Text(tab.label),
                                    selected: _mode == tab,
                                    onSelected: busy
                                        ? null
                                        : (_) {
                                            setState(() {
                                              _mode = tab;
                                              _feedbackMessage = null;
                                            });
                                          },
                                  ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            if (_mode == _AuthTabMode.login)
                              _buildPasswordLoginForm(tokens, busy)
                            else if (_mode == _AuthTabMode.register)
                              _buildPasswordRegisterForm(tokens, busy)
                            else
                              _buildPasswordResetForm(tokens, busy),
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
                              '快捷登录方式',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: tokens.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '不同登录方式严格按各自平台身份隔离，绝不按昵称自动合并账号。',
                              style: TextStyle(
                                fontSize: 12,
                                height: 1.45,
                                color: tokens.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 10),
                            _buildPolicyCheckbox(tokens),
                            const SizedBox(height: 10),
                            MochiGoldPillButton(
                              label: busy ? '处理中…' : '微信快捷登录',
                              expand: true,
                              height: 46,
                              outlined: true,
                              onTap: busy ? () {} : _startWechatLogin,
                            ),
                            if (widget.authController.supportsAppleSignInUi) ...[
                              const SizedBox(height: 10),
                              MochiGoldPillButton(
                                label: busy ? '处理中…' : '通过 Apple 登录',
                                expand: true,
                                height: 46,
                                secondaryDark: true,
                                onTap: busy ? () {} : _startAppleLogin,
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextButton(
                        onPressed: widget.onCancel,
                        child: Text(
                          '取消并返回刚才的页面',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: tokens.textSecondary,
                          ),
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

  Widget _buildPolicyCheckbox(MochiThemeTokens tokens) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Checkbox(
          value: _agreedPolicy,
          onChanged: (v) => setState(() => _agreedPolicy = v ?? false),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  '我已阅读并同意 ',
                  style: TextStyle(fontSize: 12, color: tokens.textSecondary),
                ),
                InkWell(
                  onTap: _showPolicyPreviewDialog,
                  child: Text(
                    '《用户协议与隐私政策》(${widget.authController.activePolicyVersion})',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: tokens.amberText,
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPasswordLoginForm(MochiThemeTokens tokens, bool busy) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          key: const Key('auth_login_username_field'),
          controller: _loginUserCtrl,
          enabled: !busy,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(
            labelText: '账号名',
            hintText: '输入注册时的账号名',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          key: const Key('auth_login_password_field'),
          controller: _loginPassCtrl,
          enabled: !busy,
          obscureText: true,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) {
            if (!busy) {
              _submitPasswordLogin();
            }
          },
          decoration: const InputDecoration(
            labelText: '密码',
            hintText: '输入登录密码',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 14),
        MochiGoldPillButton(
          key: const Key('auth_login_submit_btn'),
          label: busy ? '登录中…' : '立即登录',
          expand: true,
          height: 48,
          fontSize: 15,
          onTap: busy ? () {} : _submitPasswordLogin,
        ),
      ],
    );
  }

  Widget _buildPasswordRegisterForm(MochiThemeTokens tokens, bool busy) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          key: const Key('auth_register_username_field'),
          controller: _regUserCtrl,
          enabled: !busy,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(
            labelText: '账号名（3～32 位字母/数字/_/-）',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          key: const Key('auth_register_password_field'),
          controller: _regPassCtrl,
          enabled: !busy,
          obscureText: true,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(
            labelText: '设置密码（8～128 位）',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          key: const Key('auth_register_confirm_field'),
          controller: _regConfirmCtrl,
          enabled: !busy,
          obscureText: true,
          textInputAction: TextInputAction.done,
          decoration: const InputDecoration(
            labelText: '确认密码',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          '说明：注册协议同意与「个人记录保存」彼此独立，新账号默认关闭记录保存。',
          style: TextStyle(fontSize: 12, color: tokens.textSecondary),
        ),
        const SizedBox(height: 12),
        MochiGoldPillButton(
          key: const Key('auth_register_submit_btn'),
          label: busy ? '注册中…' : '同意协议并注册',
          expand: true,
          height: 48,
          fontSize: 15,
          onTap: busy ? () {} : _submitPasswordRegister,
        ),
      ],
    );
  }

  Widget _buildPasswordResetForm(MochiThemeTokens tokens, bool busy) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '第 1 步：向已绑定并验证的恢复邮箱发送重置令牌',
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: tokens.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          key: const Key('auth_reset_email_field'),
          controller: _resetEmailCtrl,
          enabled: !busy,
          keyboardType: TextInputType.emailAddress,
          decoration: const InputDecoration(
            labelText: '已验证恢复邮箱',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 10),
        MochiGoldPillButton(
          key: const Key('auth_reset_request_btn'),
          label: busy ? '发送中…' : '发送密码重置指引',
          expand: true,
          height: 44,
          outlined: true,
          onTap: busy ? () {} : _submitResetRequest,
        ),
        const SizedBox(height: 16),
        Divider(height: 1, color: tokens.dividerColor),
        const SizedBox(height: 14),
        Text(
          '第 2 步：输入邮件中的一次性重置令牌并设置新密码',
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: tokens.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          key: const Key('auth_reset_token_field'),
          controller: _resetTokenCtrl,
          enabled: !busy,
          decoration: const InputDecoration(
            labelText: '一次性重置令牌',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          key: const Key('auth_reset_new_password_field'),
          controller: _resetNewPassCtrl,
          enabled: !busy,
          obscureText: true,
          decoration: const InputDecoration(
            labelText: '新密码（8～128 位）',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        MochiGoldPillButton(
          key: const Key('auth_reset_confirm_btn'),
          label: busy ? '提交中…' : '确认重置密码',
          expand: true,
          height: 46,
          onTap: busy ? () {} : _submitResetConfirm,
        ),
      ],
    );
  }
}

class _FeedbackBanner extends StatelessWidget {
  const _FeedbackBanner({
    required this.message,
    required this.isError,
  });

  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isError
        ? (isDark ? const Color(0x36F87171) : const Color(0xFFFEE2E2))
        : (isDark ? const Color(0x2834D399) : const Color(0xFFDCFCE7));
    final fg = isError
        ? (isDark ? const Color(0xFFFCA5A5) : const Color(0xFF991B1B))
        : (isDark ? const Color(0xFF86EFAC) : const Color(0xFF166534));
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            isError ? Icons.error_outline_rounded : Icons.check_circle_outline_rounded,
            size: 18,
            color: fg,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: TextStyle(fontSize: 12.5, height: 1.4, color: fg),
            ),
          ),
        ],
      ),
    );
  }
}

class _PendingWechatCard extends StatelessWidget {
  const _PendingWechatCard({
    required this.challengeId,
    required this.expiresAtMs,
    required this.clock,
    required this.busy,
    required this.onCancelChallenge,
  });

  final String challengeId;
  final int expiresAtMs;
  final AppClock clock;
  final bool busy;
  final VoidCallback onCancelChallenge;

  @override
  Widget build(BuildContext context) {
    final tokens = MochiThemeTokens.of(context);
    final remainSec =
        ((expiresAtMs - clock.nowUtc().millisecondsSinceEpoch) / 1000)
            .ceil()
            .clamp(0, 3600);
    return MochiCard(
      padding: const EdgeInsets.all(14),
      selected: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '等待微信快捷确认',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: tokens.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '确认单号：$challengeId · 预计剩余 ${BeijingDateTime.formatMmSs(remainSec)}',
            style: TextStyle(fontSize: 12, color: tokens.textSecondary),
          ),
          const SizedBox(height: 10),
          MochiGoldPillButton(
            label: '取消本次微信确认',
            expand: true,
            height: 40,
            outlined: true,
            onTap: busy ? () {} : onCancelChallenge,
          ),
        ],
      ),
    );
  }
}
