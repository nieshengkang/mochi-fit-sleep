import 'dart:convert';
import 'dart:io';

/// Raised when local device persistence fails.
class DeviceStoreException implements Exception {
  const DeviceStoreException(this.message, [this.cause]);

  final String message;
  final Object? cause;

  @override
  String toString() => 'DeviceStoreException($message)';
}

/// Minimal synchronous-read / async-write local key-value storage abstraction.
abstract class LocalKeyValueStore {
  String? readString(String key);
  Future<void> writeString(String key, String value);
  Future<void> remove(String key);
}

/// Test-friendly in-memory key-value store.
class InMemoryKeyValueStore implements LocalKeyValueStore {
  InMemoryKeyValueStore([Map<String, String>? initialValues])
      : _values = Map<String, String>.from(initialValues ?? const {});

  final Map<String, String> _values;

  @override
  String? readString(String key) => _values[key];

  @override
  Future<void> writeString(String key, String value) async {
    _values[key] = value;
  }

  @override
  Future<void> remove(String key) async {
    _values.remove(key);
  }
}

/// File-backed JSON key-value store stored locally on the user's device.
class FileKeyValueStore implements LocalKeyValueStore {
  FileKeyValueStore({Directory? directory, String fileName = 'mochi_local_prefs_v1.json'})
      : _file = File(
          '${(directory ?? _resolveDefaultDirectory()).path}${Platform.pathSeparator}$fileName',
        ) {
    _load();
  }

  final File _file;
  final Map<String, String> _cache = <String, String>{};
  Future<void> _flushTail = Future<void>.value();

  static Directory _resolveDefaultDirectory() {
    final env = Platform.environment;
    String basePath;
    if (Platform.isWindows && (env['APPDATA'] ?? '').isNotEmpty) {
      basePath = env['APPDATA']!;
    } else if (Platform.isMacOS && (env['HOME'] ?? '').isNotEmpty) {
      basePath = '${env['HOME']}/Library/Application Support';
    } else if ((env['XDG_CONFIG_HOME'] ?? '').isNotEmpty) {
      basePath = env['XDG_CONFIG_HOME']!;
    } else if ((env['HOME'] ?? '').isNotEmpty) {
      basePath = '${env['HOME']}/.config';
    } else {
      basePath = Directory.systemTemp.path;
    }
    return Directory('$basePath${Platform.pathSeparator}mochi_fit_sleep');
  }

  void _load() {
    try {
      if (!_file.existsSync()) {
        return;
      }
      final raw = _file.readAsStringSync();
      if (raw.trim().isEmpty) {
        return;
      }
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        for (final entry in decoded.entries) {
          if (entry.key is String && entry.value is String) {
            _cache[entry.key as String] = entry.value as String;
          }
        }
      }
    } catch (_) {
      // Corrupt or unreadable local files safely fall back to empty defaults.
    }
  }

  // All controllers share this instance and a single temporary file. Never
  // interleave a rename with another controller's write or account cleanup.
  Future<void> _flush() {
    final write = _flushTail.then((_) => _writeSnapshot());
    // Deliver errors to this caller but keep the next write runnable.
    _flushTail = write.catchError((Object _) {});
    return write;
  }

  Future<void> _writeSnapshot() async {
    try {
      final parent = _file.parent;
      if (!parent.existsSync()) {
        parent.createSync(recursive: true);
      }
      final tempFile = File('${_file.path}.tmp');
      await tempFile.writeAsString(jsonEncode(_cache), flush: true);
      if (_file.existsSync()) {
        try {
          await tempFile.rename(_file.path);
          return;
        } on FileSystemException {
          await _file.writeAsString(jsonEncode(_cache), flush: true);
          if (tempFile.existsSync()) {
            await tempFile.delete();
          }
          return;
        }
      }
      await tempFile.rename(_file.path);
    } catch (exc) {
      throw DeviceStoreException('Failed to write ${_file.path}', exc);
    }
  }

  @override
  String? readString(String key) => _cache[key];

  @override
  Future<void> writeString(String key, String value) async {
    _cache[key] = value;
    await _flush();
  }

  @override
  Future<void> remove(String key) async {
    _cache.remove(key);
    await _flush();
  }
}
