import 'package:flutter_test/flutter_test.dart';
import 'package:mochi_fit_sleep/core/time/beijing_clock.dart';
import 'package:mochi_fit_sleep/features/home/home_controller.dart';
import 'package:mochi_fit_sleep/features/home/home_slot_resolver.dart';

import 'helpers/fake_clock.dart';

void main() {
  group('BeijingDateTime and week calculation', () {
    test('normalizes UTC across midnight into Asia/Shanghai calendar date', () {
      // 2026-12-20 17:00 UTC == 2026-12-21 01:00 Beijing (Monday).
      final bjt = BeijingDateTime.fromUtc(DateTime.utc(2026, 12, 20, 17, 0));
      expect(bjt.dayKey, '2026-12-21');
      expect(bjt.hour, 1);
      expect(bjt.weekday, DateTime.monday);
      expect(bjt.weekdayLabel, '一');
      expect(bjt.isNightThemeHour, isTrue);
      expect(bjt.isEveningSlot, isTrue);
    });

    test('computes Monday-Sunday natural week cleanly across Sunday midnight', () {
      // 2026-12-20 is Sunday; week should be 2026-12-14 (Mon) .. 2026-12-20 (Sun).
      final sunWeek = BeijingDateTime.weekDayKeys('2026-12-20');
      expect(sunWeek.first, '2026-12-14');
      expect(sunWeek.last, '2026-12-20');

      // 2026-12-21 is Monday; next week starts cleanly.
      final monWeek = BeijingDateTime.weekDayKeys('2026-12-21');
      expect(monWeek.first, '2026-12-21');
      expect(monWeek.last, '2026-12-27');
    });
  });

  group('HomeSlotResolver (A05, A06)', () {
    test('A05 exact Beijing boundaries: 03:59, 04:00, 11:59, 12:00, 14:00, 18:00', () {
      HomeSlotResolution at(int h, int m, {String? skipped, String? mood, int workouts = 0}) {
        final utc = BeijingDateTime.fromDate(2026, 12, 18, h, m).toUtc();
        return HomeSlotResolver.resolve(
          nowUtc: utc,
          skippedDayKey: skipped,
          todayJournalMood: mood,
          todayValidWorkoutCount: workouts,
        );
      }

      final r0359 = at(3, 59);
      expect(r0359.greeting, '夜深了');
      expect(r0359.heroKind, HomeHeroKind.eveningRelax);

      final r0400 = at(4, 0);
      expect(r0400.greeting, '早安');
      expect(r0400.heroKind, HomeHeroKind.morningPrompt);

      final r1159 = at(11, 59);
      expect(r1159.greeting, '早安');
      expect(r1159.heroKind, HomeHeroKind.morningPrompt);

      final r1200 = at(12, 0);
      expect(r1200.greeting, '中午好');
      expect(r1200.heroKind, HomeHeroKind.daytimeWalk);

      final r1400 = at(14, 0);
      expect(r1400.greeting, '下午好');
      expect(r1400.heroKind, HomeHeroKind.daytimeWalk);

      final r1800 = at(18, 0);
      expect(r1800.greeting, '晚上好');
      expect(r1800.heroKind, HomeHeroKind.eveningRelax);
    });

    test('skipped or journaled morning falls back to daytime/poor-mood priority and resets next day', () {
      final clock = FakeAppClock.fromBeijing(2026, 12, 18, 8, 30);
      final controller = HomeController(clock: clock);

      expect(controller.currentResolution().heroKind, HomeHeroKind.morningPrompt);

      controller.skipMorningPromptForToday();
      expect(controller.skippedDayKey, '2026-12-18');
      expect(controller.currentResolution().heroKind, HomeHeroKind.daytimeWalk);

      // Poor mood still shows gentle copy when morning prompt is already resolved.
      expect(
        controller.currentResolution(todayJournalMood: 'poor').heroKind,
        HomeHeroKind.poorMoodGentle,
      );
      expect(
        controller.currentResolution(todayJournalMood: 'good', todayValidWorkoutCount: 1).heroKind,
        HomeHeroKind.todayWorkoutDone,
      );

      // Next Beijing morning restores morning prompt automatically (A06).
      clock.setBeijingTime(2026, 12, 19, 8, 30);
      controller.refreshForClockChange();
      expect(controller.currentResolution().heroKind, HomeHeroKind.morningPrompt);
    });
  });
}
