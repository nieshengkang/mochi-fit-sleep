import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mochi_fit_sleep/core/storage/local_kv_store.dart';
import 'package:mochi_fit_sleep/core/theme/theme_controller.dart';

import 'helpers/fake_clock.dart';

void main() {
  group('ThemeController and local device storage (E09, E10)', () {
    test('E09: auto mode switches across 05:59, 06:00, 17:59, 18:00 and manual locks theme', () async {
      final clock = FakeAppClock.fromBeijing(2026, 12, 18, 5, 59);
      final store = InMemoryKeyValueStore();
      final controller = ThemeController(store: store, clock: clock);

      expect(controller.preference, ThemePreference.auto);
      expect(controller.resolvedBrightness, Brightness.dark);

      clock.setBeijingTime(2026, 12, 18, 6, 0);
      controller.refreshForClockChange();
      expect(controller.resolvedBrightness, Brightness.light);

      clock.setBeijingTime(2026, 12, 18, 17, 59);
      controller.refreshForClockChange();
      expect(controller.resolvedBrightness, Brightness.light);

      clock.setBeijingTime(2026, 12, 18, 18, 0);
      controller.refreshForClockChange();
      expect(controller.resolvedBrightness, Brightness.dark);

      // Manual light remains light even past 18:00 until auto is selected again.
      expect(await controller.setPreference(ThemePreference.light), isTrue);
      expect(controller.resolvedBrightness, Brightness.light);
      clock.setBeijingTime(2026, 12, 18, 22, 0);
      controller.refreshForClockChange();
      expect(controller.resolvedBrightness, Brightness.light);
    });

    test('E10: FileKeyValueStore persists preference locally without login; write failure updates active appearance', () async {
      final tempDir = await Directory.systemTemp.createTemp('mochi_theme_test_');
      try {
        final clock = FakeAppClock.fromBeijing(2026, 12, 18, 10, 0);
        final store = FileKeyValueStore(directory: tempDir);
        final first = ThemeController(store: store, clock: clock);

        expect(await first.setPreference(ThemePreference.dark), isTrue);

        // Recreate store + controller to verify cold-start reload without login.
        final reloaded = ThemeController(
          store: FileKeyValueStore(directory: tempDir),
          clock: clock,
        );
        expect(reloaded.preference, ThemePreference.dark);
        expect(reloaded.resolvedBrightness, Brightness.dark);
      } finally {
        if (tempDir.existsSync()) {
          await tempDir.delete(recursive: true);
        }
      }

      // Write failure still applies chosen theme in-memory and returns false (E10).
      final clock = FakeAppClock.fromBeijing(2026, 12, 18, 10, 0);
      final failing = ThemeController(
        store: FailingWriteKeyValueStore(),
        clock: clock,
      );
      expect(failing.resolvedBrightness, Brightness.light);
      final saved = await failing.setPreference(ThemePreference.dark);
      expect(saved, isFalse);
      expect(failing.preference, ThemePreference.dark);
      expect(failing.resolvedBrightness, Brightness.dark);
    });
  });
}
