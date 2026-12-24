import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/services.dart';

/// Result returned by native Sign in with Apple bridge (iOS AuthenticationServices).
class AppleSignInBridgeResult {
  const AppleSignInBridgeResult({
    required this.status,
    this.identityToken,
    this.message,
  });

  final AppleSignInBridgeStatus status;
  final String? identityToken;
  final String? message;
}

enum AppleSignInBridgeStatus {
  authorized,
  cancelled,
  unavailable,
  failed,
}

/// Platform bridge for incoming deep-link callbacks (`mochifitsleep://auth/wechat-callback`)
/// and iOS native Sign in with Apple (zero third-party plugins).
abstract class AuthPlatformBridge {
  Stream<Uri> get incomingAuthLinks;
  Future<Uri?> getInitialAuthLink();
  bool get supportsAppleSignInUi;
  Future<AppleSignInBridgeResult> requestAppleSignIn({required String nonce});
  Future<bool> openWechatMiniappChallenge({
    required String challengeId,
    required String callbackScheme,
  });
  Future<void> dispose();
}

/// Production platform-channel bridge wired to MainActivity (Android) & AppDelegate/SceneDelegate (iOS).
class MethodChannelAuthPlatformBridge implements AuthPlatformBridge {
  MethodChannelAuthPlatformBridge({
    MethodChannel? linkMethodChannel,
    EventChannel? linkEventChannel,
    MethodChannel? appleMethodChannel,
    bool? isMobileHost,
    bool? isIosHost,
  })  : _linkMethodChannel =
            linkMethodChannel ?? const MethodChannel('com.mochi.fitsleep/auth_links'),
        _linkEventChannel =
            linkEventChannel ?? const EventChannel('com.mochi.fitsleep/auth_links/events'),
        _appleMethodChannel =
            appleMethodChannel ?? const MethodChannel('com.mochi.fitsleep/apple_auth'),
        _isMobileHost = isMobileHost ?? (Platform.isAndroid || Platform.isIOS),
        _isIosHost = isIosHost ?? Platform.isIOS;

  final MethodChannel _linkMethodChannel;
  final EventChannel _linkEventChannel;
  final MethodChannel _appleMethodChannel;
  final bool _isMobileHost;
  final bool _isIosHost;

  final StreamController<Uri> _controller = StreamController<Uri>.broadcast();
  StreamSubscription<dynamic>? _subscription;
  bool _listening = false;
  bool _disposed = false;

  void _ensureListening() {
    if (_listening || _disposed || !_isMobileHost) {
      return;
    }
    _listening = true;
    try {
      _subscription = _linkEventChannel.receiveBroadcastStream().listen(
        (dynamic raw) {
          if (raw is String && raw.trim().isNotEmpty && !_disposed) {
            final uri = Uri.tryParse(raw.trim());
            if (uri != null) {
              _controller.add(uri);
            }
          }
        },
        onError: (Object _) {
          // Ignore malformed platform link events rather than crashing UI.
        },
      );
    } on MissingPluginException {
      // Non-mobile/test host without native channel.
    } on PlatformException {
      // Ignore setup errors on unsupported host.
    }
  }

  @override
  Stream<Uri> get incomingAuthLinks {
    _ensureListening();
    return _controller.stream;
  }

  @override
  Future<Uri?> getInitialAuthLink() async {
    if (!_isMobileHost || _disposed) {
      return null;
    }
    try {
      final raw = await _linkMethodChannel.invokeMethod<String>('getInitialLink');
      if (raw == null || raw.trim().isEmpty) {
        return null;
      }
      return Uri.tryParse(raw.trim());
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  @override
  bool get supportsAppleSignInUi => _isIosHost;

  @override
  Future<AppleSignInBridgeResult> requestAppleSignIn({required String nonce}) async {
    if (!_isIosHost) {
      return const AppleSignInBridgeResult(
        status: AppleSignInBridgeStatus.unavailable,
        message: '「通过 Apple 登录」仅在 iOS 设备提供。',
      );
    }
    try {
      final res = await _appleMethodChannel.invokeMapMethod<String, dynamic>(
        'signIn',
        <String, Object?>{'nonce': nonce},
      );
      if (res == null) {
        return const AppleSignInBridgeResult(
          status: AppleSignInBridgeStatus.unavailable,
          message: '当前设备暂未开启 Apple 登录能力。',
        );
      }
      final status = (res['status'] as String?) ?? 'unavailable';
      final token = res['identityToken'] as String?;
      final message = res['message'] as String?;
      switch (status) {
        case 'authorized':
          if (token != null && token.length >= 16) {
            return AppleSignInBridgeResult(
              status: AppleSignInBridgeStatus.authorized,
              identityToken: token,
            );
          }
          return const AppleSignInBridgeResult(
            status: AppleSignInBridgeStatus.failed,
            message: '未能获取有效的 Apple 身份令牌，请稍后重试。',
          );
        case 'cancelled':
          return const AppleSignInBridgeResult(
            status: AppleSignInBridgeStatus.cancelled,
            message: '已取消 Apple 登录。',
          );
        case 'unavailable':
          return AppleSignInBridgeResult(
            status: AppleSignInBridgeStatus.unavailable,
            message: message ?? '当前测试包尚未配置 Apple 登录资质，请使用其他方式或继续游客体验。',
          );
        default:
          return AppleSignInBridgeResult(
            status: AppleSignInBridgeStatus.failed,
            message: message ?? 'Apple 登录未能完成，请稍后重试。',
          );
      }
    } on MissingPluginException {
      return const AppleSignInBridgeResult(
        status: AppleSignInBridgeStatus.unavailable,
        message: '当前环境暂未接入 Apple 登录能力。',
      );
    } on PlatformException catch (exc) {
      return AppleSignInBridgeResult(
        status: AppleSignInBridgeStatus.failed,
        message: exc.message ?? 'Apple 登录未能完成，请稍后重试。',
      );
    }
  }

  @override
  Future<bool> openWechatMiniappChallenge({
    required String challengeId,
    required String callbackScheme,
  }) async {
    // WeChat Open Platform / MiniApp SDK launch requires formal GI credentials
    // and stays fail-closed until approved.
    return false;
  }

  @override
  Future<void> dispose() async {
    _disposed = true;
    await _subscription?.cancel();
    _subscription = null;
    await _controller.close();
  }
}
