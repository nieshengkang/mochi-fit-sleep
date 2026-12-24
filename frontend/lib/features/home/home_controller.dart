import 'package:material_ui/material_ui.dart';

import '../../core/time/beijing_clock.dart';
import 'home_slot_resolver.dart';

class MochiCompanionLook {
  const MochiCompanionLook({
    required this.assetPath,
    required this.bubble,
  });

  final String assetPath;
  final String bubble;
}

/// Manages 02 Home interactive UI state (display-only skip preference & companion pokes).
class HomeController extends ChangeNotifier {
  HomeController({required this._clock});

  static const List<MochiCompanionLook> _dayLooks = <MochiCompanionLook>[
    MochiCompanionLook(
      assetPath: 'assets/images/ip_mood_greet.webp',
      bubble: '今天也陪你呀',
    ),
    MochiCompanionLook(
      assetPath: 'assets/images/ip_mood_happy.webp',
      bubble: '摸摸我的头',
    ),
    MochiCompanionLook(
      assetPath: 'assets/images/ip_mood_victory.webp',
      bubble: '为你加油！',
    ),
  ];

  static const List<MochiCompanionLook> _eveningLooks = <MochiCompanionLook>[
    MochiCompanionLook(
      assetPath: 'assets/images/ip_sleep_drowsy.webp',
      bubble: '晚安，明天见',
    ),
    MochiCompanionLook(
      assetPath: 'assets/images/ip_mood_happy.webp',
      bubble: '轻轻闭上眼',
    ),
    MochiCompanionLook(
      assetPath: 'assets/images/ip_mood_greet.webp',
      bubble: '我在这儿呢',
    ),
  ];

  final AppClock _clock;
  String? _skippedDayKey;
  int _companionIndex = 0;

  String? get skippedDayKey => _skippedDayKey;
  int get companionIndex => _companionIndex;

  HomeSlotResolution currentResolution({
    String? todayJournalMood,
    int todayValidWorkoutCount = 0,
  }) {
    return HomeSlotResolver.resolve(
      nowUtc: _clock.nowUtc(),
      skippedDayKey: _skippedDayKey,
      todayJournalMood: todayJournalMood,
      todayValidWorkoutCount: todayValidWorkoutCount,
    );
  }

  MochiCompanionLook companionLook({required bool isEvening}) {
    final looks = isEvening ? _eveningLooks : _dayLooks;
    return looks[_companionIndex % looks.length];
  }

  /// Tapping Mochi cycles 3 expressions & bubbles without creating records/rewards.
  void pokeCompanion() {
    _companionIndex = (_companionIndex + 1) % 3;
    notifyListeners();
  }

  /// Records display-only skip preference for today's Beijing date (A06).
  /// Never writes a journal record or increments night count; resets next day.
  void skipMorningPromptForToday() {
    _skippedDayKey = BeijingDateTime.fromUtc(_clock.nowUtc()).dayKey;
    notifyListeners();
  }

  /// Clears account-scoped display state upon logout, account switch, or deletion (E06).
  void resetAccountScopedState() {
    if (_skippedDayKey == null) {
      return;
    }
    _skippedDayKey = null;
    notifyListeners();
  }

  void refreshForClockChange() {
    notifyListeners();
  }
}
