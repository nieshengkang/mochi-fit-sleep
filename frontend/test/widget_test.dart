import 'dart:convert';

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mochi_fit_sleep/core/session/session_auth_state.dart';
import 'package:mochi_fit_sleep/core/storage/local_kv_store.dart';
import 'package:mochi_fit_sleep/features/workout/sport_timer_page.dart';
import 'package:mochi_fit_sleep/features/workout/workout_controller.dart';
import 'package:mochi_fit_sleep/main.dart';

import 'helpers/fake_clock.dart';
import 'helpers/fake_sleep_audio_engine.dart';

void main() {
  testWidgets('A01 & A05: opens directly on 02 Home without login gate and refreshes across Beijing slots', (
    WidgetTester tester,
  ) async {
    final clock = FakeAppClock.fromBeijing(2026, 12, 18, 3, 59);
    final store = InMemoryKeyValueStore();

    await tester.pumpWidget(
      MochiFitSleepApp(
        clock: clock,
        store: store,
        enableBoundaryTimer: false,
      ),
    );
    await tester.pump();

    expect(find.text('夜深了'), findsOneWidget);
    expect(find.text('去听雨声 ›'), findsOneWidget);

    // 04:00 morning prompt.
    clock.setBeijingTime(2026, 12, 18, 4, 0);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(find.text('早安'), findsOneWidget);
    expect(find.text('昨晚休息得怎么样？'), findsOneWidget);

    // Skip morning prompt -> falls back to daytime walk suggestion.
    await tester.tap(find.text('今天先跳过'));
    await tester.pump();
    expect(find.text('一起出去走走吧！'), findsOneWidget);

    // 14:00 afternoon greeting, 18:00 evening relax.
    clock.setBeijingTime(2026, 12, 18, 14, 0);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(find.text('下午好'), findsOneWidget);

    clock.setBeijingTime(2026, 12, 18, 18, 0);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(find.text('晚上好'), findsOneWidget);
    expect(find.text('去听雨声 ›'), findsOneWidget);

    // Guest can freely visit 03 Sport, 04 Sleep, 05 Profile, and 09 Wardrobe without login.
    await tester.tap(find.text('运动'));
    await tester.pumpAndSettle();
    expect(find.text('运动打卡'), findsOneWidget);

    await tester.tap(find.text('助眠'));
    await tester.pumpAndSettle();
    expect(find.text('安心好眠'), findsOneWidget);

    await tester.tap(find.text('我的'));
    await tester.pumpAndSettle();
    expect(find.text('游客模式'), findsOneWidget);

    await tester.tap(find.text('煤球装扮'));
    await tester.pumpAndSettle();
    expect(find.text('煤球装扮 · 5 / 6'), findsOneWidget);
    await tester.ensureVisible(find.text('猫耳耳机'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('猫耳耳机'));
    await tester.pump();
    expect(find.text('戴上猫耳耳机，和煤球一起听雨。'), findsOneWidget);
  });

  testWidgets('B01 & B10: 03 Sport shows strength and kettlebell in row 3 and opens matching timer states', (
    WidgetTester tester,
  ) async {
    final clock = FakeAppClock.fromBeijing(2026, 12, 18, 15, 0);
    await tester.pumpWidget(
      MochiFitSleepApp(
        clock: clock,
        store: InMemoryKeyValueStore(),
        enableBoundaryTimer: false,
      ),
    );

    await tester.tap(find.text('运动'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('力量训练'));
    final strengthTopLeft = tester.getTopLeft(find.text('力量训练'));
    final kettlebellTopLeft = tester.getTopLeft(find.text('壶铃训练'));
    expect(strengthTopLeft.dx, lessThan(kettlebellTopLeft.dx));
    expect((strengthTopLeft.dy - kettlebellTopLeft.dy).abs(), lessThan(8));

    // Start Strength Training (20:00).
    await tester.tap(find.text('力量训练'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('力量训练 · 进行中'), findsOneWidget);
    expect(find.text('20:00'), findsNWidgets(2));
    expect(find.text('00:00'), findsOneWidget);

    // Pause keeps remaining unchanged while clock advances.
    await tester.ensureVisible(find.byIcon(Icons.pause_rounded));
    await tester.pump();
    await tester.tap(find.byIcon(Icons.pause_rounded));
    await tester.pump();
    expect(find.text('力量训练 · 已暂停'), findsOneWidget);
    clock.advance(const Duration(seconds: 45));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('00:00'), findsOneWidget);
  });

  testWidgets('B03 & B04 & B09: short tap, slide-out cancel, lifecycle blur cancel, back confirm, 1.5s hold, and stretch-to-rain return', (
    WidgetTester tester,
  ) async {
    final clock = FakeAppClock.fromBeijing(2026, 12, 18, 20, 0);
    final sleepEngine = FakeSleepAudioEngine();
    addTearDown(sleepEngine.dispose);
    await tester.pumpWidget(
      MochiFitSleepApp(
        clock: clock,
        store: InMemoryKeyValueStore(),
        sleepAudioEngine: sleepEngine,
        enableBoundaryTimer: false,
      ),
    );

    // Start Stretch from 04 Sleep Overview (B09).
    await tester.tap(find.text('助眠'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('先拉伸 10 分钟'));
    await tester.tap(find.text('先拉伸 10 分钟'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('睡前拉伸 · 进行中'), findsOneWidget);

    // Run 305 seconds (valid >= 300s).
    clock.advance(const Duration(seconds: 305));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('05:05'), findsOneWidget);

    // B04: Back button opens confirm dialog and pauses timer while dialog is open.
    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();
    expect(find.text('现在结束运动？'), findsOneWidget);
    clock.advance(const Duration(seconds: 60)); // Wait time in dialog MUST NOT count.
    await tester.tap(find.text('继续训练'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('05:05'), findsOneWidget);
    expect(find.text('睡前拉伸 · 进行中'), findsOneWidget);

    // B03 Case 1: short tap (<1500ms) -> hint, stays in timer.
    final holdFinder = find.descendant(
      of: find.byType(HoldToEndButton),
      matching: find.byType(Listener),
    );
    await tester.ensureVisible(holdFinder);
    final holdCenter = tester.getCenter(holdFinder);
    final gesture1 = await tester.startGesture(holdCenter, kind: PointerDeviceKind.touch);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await gesture1.up();
    await tester.pump();
    expect(find.text('睡前拉伸 · 进行中'), findsOneWidget);
    expect(holdFinder, findsOneWidget);

    // B03 Case 2: 1s press then release -> no settle.
    final gesture2 = await tester.startGesture(holdCenter, kind: PointerDeviceKind.touch);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1000));
    await gesture2.up();
    await tester.pump();
    expect(find.text('睡前拉伸 · 进行中'), findsOneWidget);

    // B03 Case 3: slide pointer outside button bounds -> cancels immediately.
    final gesture3 = await tester.startGesture(holdCenter, kind: PointerDeviceKind.touch);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await gesture3.moveBy(const Offset(140, 0));
    await tester.pump(const Duration(milliseconds: 1100));
    await gesture3.up();
    await tester.pump();
    expect(find.text('睡前拉伸 · 进行中'), findsOneWidget);

    // B03 Case 4: focus loss / background during hold -> cancels immediately.
    final gesture4 = await tester.startGesture(holdCenter, kind: PointerDeviceKind.touch);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump(const Duration(milliseconds: 1000));
    await gesture4.up();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(find.text('睡前拉伸 · 进行中'), findsOneWidget);

    // B03 Case 5: continuous 1.5s hold settles exactly once.
    final gesture5 = await tester.startGesture(holdCenter, kind: PointerDeviceKind.touch);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1550));
    await tester.pump();
    await gesture5.up();
    await tester.pumpAndSettle();

    expect(find.text('提前结束，也很棒！'), findsOneWidget);
    expect(find.text('游客体验结果 · 离开后不保留'), findsOneWidget);

    // A02/A03: tapping "登录保存本次记录" opens 01 Login/Register; cancelling
    // returns to 06 result page without losing the finished workout result.
    await tester.tap(find.text('登录保存本次记录'));
    await tester.pumpAndSettle();
    expect(find.text('登录与注册'), findsOneWidget);
    await tester.tap(find.text('暂不登录'));
    await tester.pumpAndSettle();
    expect(find.text('提前结束，也很棒！'), findsOneWidget);

    // B09: Stretch result rain button -> opens 07 Sleep Player, starts playback -> back returns to 04 Sleep Overview.
    await tester.ensureVisible(find.text('听一会儿雨声'));
    await tester.tap(find.text('听一会儿雨声'));
    await tester.pumpAndSettle();
    expect(find.text('助眠播放器'), findsOneWidget);
    expect(sleepEngine.startCallCount, 1);
    await tester.ensureVisible(find.text('返回助眠'));
    await tester.tap(find.text('返回助眠'));
    await tester.pumpAndSettle();
    expect(find.text('安心好眠'), findsOneWidget);
  });

  testWidgets('B07: startup restores authorized paused snapshot with prompt instead of adding overnight duration', (
    WidgetTester tester,
  ) async {
    final startedAt = DateTime.utc(2026, 12, 18, 14, 0);
    final clock = FakeAppClock.fromBeijing(2026, 12, 19, 9, 0);
    final store = InMemoryKeyValueStore({
      WorkoutController.recoveryStorageKey: jsonEncode({
        'sessionId': 'recover-1',
        'typeId': 'walk',
        'plannedSeconds': 600,
        'startedAtUtcIso': startedAt.toIso8601String(),
        'accumulatedMs': 315000,
        'accountId': 'acc-authorized',
      }),
    });

    await tester.pumpWidget(
      MochiFitSleepApp(
        clock: clock,
        store: store,
        authState: const SessionAuthState(
          isLoggedIn: true,
          saveEnabled: true,
          accountId: 'acc-authorized',
        ),
        enableBoundaryTimer: false,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('继续上次的运动？'), findsOneWidget);
    expect(find.textContaining('05:15'), findsWidgets);

    await tester.tap(find.text('结束并查看结果'));
    await tester.pumpAndSettle();
    expect(find.text('提前结束，也很棒！'), findsOneWidget);
    await tester.tap(find.text('返回运动'));
    await tester.pumpAndSettle();
    expect(find.text('运动打卡'), findsOneWidget);
  });

  testWidgets('E09 & E10 & E07: mid-workout theme switch preserves timer, shows toast on write failure, and fits 320px at 1.6x text scale without overflow', (
    WidgetTester tester,
  ) async {
    final clock = FakeAppClock.fromBeijing(2026, 12, 18, 10, 0);
    final failingStore = FailingWriteKeyValueStore();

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
          store: failingStore,
          enableBoundaryTimer: false,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // Skip morning prompt first so daytime walk suggestion renders.
    await tester.ensureVisible(find.text('今天先跳过'));
    await tester.tap(find.text('今天先跳过'));
    await tester.pumpAndSettle();

    // Start walk workout from 02 Home hero safety modal.
    await tester.ensureVisible(find.text('轻松走 10 分钟 ›'));
    await tester.tap(find.text('轻松走 10 分钟 ›'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '开始轻松走 · 10 分钟'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('轻松走 · 进行中'), findsOneWidget);
    expect(tester.takeException(), isNull);

    clock.advance(const Duration(seconds: 25));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('00:25'), findsOneWidget);

    // Switch theme mid-workout via AppBar action; write failure notifies but updates appearance without resetting timer.
    await tester.tap(find.byTooltip('主题模式'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.ensureVisible(find.text('夜间'));
    await tester.tap(find.text('夜间'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('本次已切换，未能保存主题偏好'), findsOneWidget);
    expect(find.text('轻松走 · 进行中'), findsOneWidget);

    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).last);
    expect(scaffold.backgroundColor, const Color(0xFF0D1324));
    expect(tester.takeException(), isNull);
  });
}
