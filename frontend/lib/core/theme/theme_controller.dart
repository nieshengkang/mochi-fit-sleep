import 'package:material_ui/material_ui.dart';

import '../storage/local_kv_store.dart';
import '../time/beijing_clock.dart';

enum ThemePreference {
  auto('auto', '自动昼夜', '06:00 切换白天，18:00 切换夜间'),
  light('light', '白天', '浅灰底色与暖白卡片'),
  dark('dark', '夜间', '深蓝底色与柔和星光');

  const ThemePreference(this.id, this.title, this.description);

  final String id;
  final String title;
  final String description;

  static ThemePreference parseOrDefault(String? raw) {
    for (final mode in ThemePreference.values) {
      if (mode.id == raw) {
        return mode;
      }
    }
    return ThemePreference.auto;
  }
}

/// Manages local-only theme preference independently from login/account state.
class ThemeController extends ChangeNotifier {
  ThemeController({
    required LocalKeyValueStore store,
    required this._clock,
  })  : _store = store,
        _preference = ThemePreference.parseOrDefault(store.readString(storageKey)) {
    _resolvedBrightness = _computeBrightness();
  }

  static const String storageKey = 'mochi_theme_preference_v1';

  final LocalKeyValueStore _store;
  final AppClock _clock;
  ThemePreference _preference;
  late Brightness _resolvedBrightness;

  ThemePreference get preference => _preference;
  Brightness get resolvedBrightness => _resolvedBrightness;
  bool get isDark => _resolvedBrightness == Brightness.dark;

  Brightness _computeBrightness() {
    switch (_preference) {
      case ThemePreference.light:
        return Brightness.light;
      case ThemePreference.dark:
        return Brightness.dark;
      case ThemePreference.auto:
        final bjt = BeijingDateTime.fromUtc(_clock.nowUtc());
        return bjt.isNightThemeHour ? Brightness.dark : Brightness.light;
    }
  }

  /// Updates theme immediately in memory, then attempts local device write.
  /// Returns `true` if persisted cleanly, `false` if storage failed (E10).
  Future<bool> setPreference(ThemePreference mode) async {
    final prevPref = _preference;
    final prevBrightness = _resolvedBrightness;
    _preference = mode;
    _resolvedBrightness = _computeBrightness();
    if (prevPref != _preference || prevBrightness != _resolvedBrightness) {
      notifyListeners();
    }
    try {
      await _store.writeString(storageKey, mode.id);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Re-evaluates auto theme after Beijing boundary crossing or app resume.
  void refreshForClockChange() {
    final next = _computeBrightness();
    if (next != _resolvedBrightness) {
      _resolvedBrightness = next;
      notifyListeners();
    }
  }
}
