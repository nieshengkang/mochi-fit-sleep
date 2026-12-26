import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mochi_fit_sleep/core/storage/local_kv_store.dart';
import 'package:mochi_fit_sleep/main.dart';

import 'helpers/fake_clock.dart';
import 'helpers/fake_sleep_audio_engine.dart';

void main() {
  for (final (size, scale, hour) in [
    (const Size(320, 568), 1.6, 7),
    (const Size(390, 844), 1.0, 15),
    (const Size(768, 1024), 1.6, 22),
  ]) {
    testWidgets('Guest navigation and rain control at $size, scale $scale, hour $hour', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final engine = FakeSleepAudioEngine();
      addTearDown(engine.dispose);
      await tester.pumpWidget(MediaQuery(
        data: MediaQueryData(size: size, textScaler: TextScaler.linear(scale)),
        child: MochiFitSleepApp(
          clock: FakeAppClock.fromBeijing(2026, 12, 18, hour, 0),
          store: InMemoryKeyValueStore(),
          sleepAudioEngine: engine,
          enableBoundaryTimer: false,
        ),
      ));
      await tester.pumpAndSettle();
      for (final tab in ['运动', '我的', '助眠']) {
        expect(find.text(tab).hitTestable(), findsOneWidget);
        await tester.tap(find.text(tab));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
      final play = find.bySemanticsLabel('播放雨声');
      await tester.ensureVisible(play);
      await tester.tap(play);
      await tester.pumpAndSettle();
      expect(find.text('助眠播放器'), findsOneWidget);
      await tester.ensureVisible(find.text('返回助眠'));
      await tester.tap(find.text('返回助眠'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.bySemanticsLabel('暂停雨声'));
      await tester.tap(find.bySemanticsLabel('暂停雨声'));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('继续雨声'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
