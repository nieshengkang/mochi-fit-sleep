import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mochi_fit_sleep/core/audio/sleep_audio_engine.dart';
import 'package:mochi_fit_sleep/core/storage/local_kv_store.dart';
import 'package:mochi_fit_sleep/main.dart';

import 'helpers/fake_clock.dart';
import 'helpers/fake_sleep_audio_engine.dart';

void main() {
  testWidgets('C01 & C02: 02 opens 07 without autoplay; 04 play button starts & pauses in place', (
    WidgetTester tester,
  ) async {
    final clock = FakeAppClock.fromBeijing(2026, 12, 19, 21, 0);
    final engine = FakeSleepAudioEngine();
    addTearDown(engine.dispose);

    await tester.pumpWidget(
      MochiFitSleepApp(
        clock: clock,
        store: InMemoryKeyValueStore(),
        sleepAudioEngine: engine,
        enableBoundaryTimer: false,
      ),
    );
    await tester.pumpAndSettle();

    // C01: Opening 07 from 02 must NOT auto-play.
    await tester.tap(find.text('去听雨声 ›'));
    await tester.pumpAndSettle();
    expect(find.text('助眠播放器'), findsOneWidget);
    expect(find.text('准备就绪 · 轻触播放'), findsOneWidget);
    expect(find.text('00:00 / 30:00'), findsOneWidget);
    expect(engine.startCallCount, 0);
    // Fail-closed Q01 notice must be visible.
    expect(find.textContaining('Q01'), findsOneWidget);

    // Return to 02 -> go to 04 -> tap circular play button starts & opens 07.
    await tester.ensureVisible(find.text('返回今日'));
    await tester.tap(find.text('返回今日'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('助眠'));
    await tester.pumpAndSettle();
    expect(find.text('安心好眠'), findsOneWidget);

    // Tapping card title opens 07 without starting playback.
    await tester.tap(find.text('雨声与猫呼噜 · 30 分钟'));
    await tester.pumpAndSettle();
    expect(engine.startCallCount, 0);
    await tester.ensureVisible(find.text('返回助眠'));
    await tester.tap(find.text('返回助眠'));
    await tester.pumpAndSettle();

    // Tapping circular play button on 04 starts playback and enters 07.
    await tester.ensureVisible(find.bySemanticsLabel('播放雨声'));
    await tester.tap(find.bySemanticsLabel('播放雨声'));
    await tester.pumpAndSettle();
    expect(find.text('助眠播放器'), findsOneWidget);
    expect(engine.startCallCount, 1);
    expect(find.text('正在播放 · 雨声与猫呼噜'), findsOneWidget);

    // Advance 65s via engine event (flush broadcast stream microtask then rebuild).
    engine.emit(SleepAudioEngineEvent(
      type: SleepEngineEventType.progress,
      generation: engine.lastStartGeneration!,
      playedMs: 65000,
      buffering: false,
    ));
    await tester.pump();
    await tester.pump();
    expect(find.text('01:05 / 30:00'), findsOneWidget);

    // Return to 04 -> stretch label shortens, pause in place works without leaving 04.
    await tester.ensureVisible(find.text('返回助眠'));
    await tester.tap(find.text('返回助眠'));
    await tester.pumpAndSettle();
    expect(find.text('拉伸 10 分钟'), findsOneWidget);
    expect(find.text('正在播放 · 01:05'), findsOneWidget);

    await tester.ensureVisible(find.bySemanticsLabel('暂停雨声'));
    await tester.tap(find.bySemanticsLabel('暂停雨声'));
    await tester.pumpAndSettle();
    expect(find.text('安心好眠'), findsOneWidget);
    expect(find.text('已暂停 · 01:05'), findsOneWidget);
    expect(engine.pauseCallCount, 1);

    // Switch to 05 and back to 04 -> same state retained.
    await tester.tap(find.text('我的'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('助眠'));
    await tester.pumpAndSettle();
    expect(find.text('已暂停 · 01:05'), findsOneWidget);
  });

  testWidgets('C03 & C05 & C07: tier change confirm, 60:00 readout, parallel stretch keeps rain playing, fits 320px at 1.6x', (
    WidgetTester tester,
  ) async {
    final clock = FakeAppClock.fromBeijing(2026, 12, 19, 22, 0);
    final engine = FakeSleepAudioEngine();
    addTearDown(engine.dispose);

    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(320, 568),
          textScaler: TextScaler.linear(1.6),
        ),
        child: MochiFitSleepApp(
          clock: clock,
          store: InMemoryKeyValueStore(),
          sleepAudioEngine: engine,
          enableBoundaryTimer: false,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('助眠'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.bySemanticsLabel('播放雨声'));
    await tester.tap(find.bySemanticsLabel('播放雨声'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // Confirm switching tier while active: cancel keeps playing, confirm settles & switches to 60:00.
    await tester.ensureVisible(find.text('60 分钟'));
    await tester.tap(find.text('60 分钟'));
    await tester.pumpAndSettle();
    expect(find.text('要先结束这段播放吗？'), findsOneWidget);
    await tester.tap(find.text('保持当前定时'));
    await tester.pumpAndSettle();
    expect(find.text('正在播放 · 雨声与猫呼噜'), findsOneWidget);

    await tester.ensureVisible(find.text('60 分钟'));
    await tester.tap(find.text('60 分钟'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('停止并选 60 分钟'));
    await tester.pumpAndSettle();
    expect(find.text('00:00 / 60:00'), findsOneWidget);
    expect(find.text('准备就绪 · 轻触播放'), findsOneWidget);

    // Start 60m playback, return to 04, start 10m stretch -> both run independently!
    final playBtn = find.byIcon(Icons.play_arrow_rounded);
    await tester.ensureVisible(playBtn);
    await tester.tap(playBtn);
    await tester.pumpAndSettle();
    engine.emit(SleepAudioEngineEvent(
      type: SleepEngineEventType.progress,
      generation: engine.lastStartGeneration!,
      playedMs: 30000,
      buffering: false,
    ));
    await tester.pump();
    await tester.ensureVisible(find.text('返回助眠'));
    await tester.tap(find.text('返回助眠'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('拉伸 10 分钟'));
    await tester.tap(find.text('拉伸 10 分钟'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('睡前拉伸 · 进行中'), findsOneWidget);
    expect(find.textContaining('雨声播放中 · 00:30'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
