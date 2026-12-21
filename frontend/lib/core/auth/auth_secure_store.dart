import 'dart:io' show Platform;

import 'package:flutter/services.dart';

import '../storage/local_kv_store.dart';

/// Isolated credential store dedicated to authentication secrets (`sessionToken`,
/// deletion `statusToken`, `deviceBindingSeed`, pending WeChat challenge).
/// Kept strictly separate from device-level `ThemeController` preferences (E10).
abstract class AuthSecureStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

/// In-memory secure store for deterministic unit and widget tests.
class InMemoryAuthSecureStore implements AuthSecureStore {
  InMemoryAuthSecureStore([Map<String, String>? initialValues])
      : _values = Map<String, String>.from(initialValues ?? const {});

  final Map<String, String> _values;

  Map<String, String> snapshot() => Map<String, String>.unmodifiable(_values);

  @override
  Future<String?> read(String key) async => _values[key];

  @override
  Future<void> write(String key, String value) async {
    _values[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    _values.remove(key);
  }
}

/// Platform-channel secure store backed by iOS Keychain and Android KeyStore
/// AES-GCM encrypted private preferences (zero third-party plugins).
class MethodChannelAuthSecureStore implements AuthSecureStore {
  MethodChannelAuthSecureStore({
    MethodChannel? channel,
    bool? useNativeChannel,
    LocalKeyValueStore? desktopFallbackStore,
  })  : _channel = channel ?? const MethodChannel('com.mochi.fitsleep/secure_store'),
        _useNativeChannel = useNativeChannel ?? (Platform.isAndroid || Platform.isIOS),
        _fallbackStore = desktopFallbackStore;

  final MethodChannel _channel;
  final bool _useNativeChannel;
  LocalKeyValueStore? _fallbackStore;

  LocalKeyValueStore _ensureFallback() {
    return _fallbackStore ??= FileKeyValueStore(fileName: 'mochi_auth_vault_v1.json');
  }

  @override
  Future<String?> read(String key) async {
    if (_useNativeChannel) {
      try {
        return await _channel.invokeMethod<String>(
          'read',
          <String, Object?>{'key': key},
        );
      } on MissingPluginException {
        // Test/desktop fallback only when native channel is absent.
      } on PlatformException {
        return null;
      }
    }
    return _ensureFallback().readString(key);
  }

  @override
  Future<void> write(String key, String value) async {
    if (_useNativeChannel) {
      try {
        await _channel.invokeMethod<void>(
          'write',
          <String, Object?>{'key': key, 'value': value},
        );
        return;
      } on MissingPluginException {
        // Fallback for non-mobile test host.
      } on PlatformException catch (exc) {
        throw DeviceStoreException('Secure storage write failed for $key', exc);
      }
    }
    await _ensureFallback().writeString(key, value);
  }

  @override
  Future<void> delete(String key) async {
    if (_useNativeChannel) {
      try {
        await _channel.invokeMethod<void>(
          'delete',
          <String, Object?>{'key': key},
        );
        return;
      } on MissingPluginException {
        // Fallback for non-mobile test host.
      } on PlatformException {
        // Best-effort delete during logout/cleanup.
        return;
      }
    }
    await _ensureFallback().remove(key);
  }
}
