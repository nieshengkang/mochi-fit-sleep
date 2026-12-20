# APP-08 验证记录 · 并发音频与锁屏验证

- **日期**：`2026-12-19`
- **分支 / Worktree**：`feat/APP-08-concurrent-audio-lockscreen`（`F:\chongwu\wt-app-08`，基于 `origin/develop @ acbaa5b`）
- **开发范围**：
  - `frontend/lib/core/audio/`：`sleep_audio_models.dart`（对齐 OpenAPI `SleepSessionCreateRequest` 字段枚举与 `fail-closed` 常量 `kBackgroundPlaybackPromiseEnabled = false`）、`sleep_audio_engine.dart`（`SleepAudioEngine` 抽象 + `MethodChannelSleepAudioEngine` 平台桥接与可取消超时保护）、`sleep_audio_controller.dart`（单实例状态机、`generation` 令牌、缓冲排除、末 15s 渐弱窗口、授权快照与撤回/切号钩子、`C08` 异常重启静默收敛）；
  - UI 接线：`sleep_player_page.dart`（替代原 `sleep_player_preview_page.dart`）、`sleep_overview_page.dart`（`04`/`07` 共享进度与原地暂停/继续、有会话时文案切为「拉伸 10 分钟」）、`sport_timer_page.dart`（并行听雨状态提示条，不合并计时）、`mochi_app.dart`（根级单实例与生命周期同步）；
  - 原生 Android：`AndroidManifest.xml`（仅新增 `FOREGROUND_SERVICE`、`FOREGROUND_SERVICE_MEDIA_PLAYBACK`、`WAKE_LOCK`、`POST_NOTIFICATIONS` 与 `SleepAudioService`）、`SleepAudioService.kt`（平台 `AudioTrack` + `AudioFocus` + `ACTION_AUDIO_BECOMING_NOISY` + `MediaSession` 禁拖动 + 前台通知 + 末 15s 线性渐弱）、`MainActivity.kt`（`MethodChannel` / `EventChannel` 绑定）；
  - 原生 iOS：`Info.plist`（仅新增 `UIBackgroundModes: [audio]`）、`AppDelegate.swift`（`AVFoundation` `AVAudioEngine` / `AVAudioPlayerNode` + `AVAudioSession(.playback)` + 来电中断与拔耳机监听不自动续播 + `MPNowPlayingInfoCenter` / `MPRemoteCommandCenter` 禁拖动）；
  - 测试：`test/helpers/fake_sleep_audio_engine.dart`、`test/sleep_audio_controller_test.dart`、`test/sleep_audio_widget_test.dart`，并更新 `test/widget_test.dart` 的 `B09` 用例注入 `FakeSleepAudioEngine`。
- **音源声明**：双端原生内置 6 秒确定性合成循环音轨（雨声与轻柔呼噜），**严格作为非正式商用技术联调占位音源**，未复制 `prototype/js/audio.js`，已预留 `SleepTrackSpec` / `trackId`（默认 `rain_purr_v1`）供正式授权预混音源无缝替换。
- **未修改范围**：未触碰 `e2e/ble/`、`backend/`、`docs/03-database/`、`docs/04-api/`、保护基线（`prototype/`、`assets/`、`产品形象ip/`、`图标精修版/`、[01-PRD](../../../../docs/01-prd/01-PRD-煤球运动睡眠助手-v1.0.md)），也未新增任何第三方 Dart/Maven/CocoaPods 依赖（`pubspec.yaml` / `pubspec.lock` 零变更）。

## 1. Docker 容器实测结果（`mochi-flutter-builder:3.50.3` / `Flutter 3.50.3` / `Dart 3.14.3`）

- `flutter analyze`：**`No issues found! (ran in 18.8s)`**
- `flutter test`：**`00:13 +25: All tests passed!`**（原有 17 项 + 新增 `APP-08` 8 项单测/Widget 用例全部通过）
- `flutter build apk --debug`：**`✓ Built build/app/outputs/flutter-apk/app-debug.apk`**（耗时 `393.2s`，APK 实测 **`153M`**，验证后已清理 `build/`、`.dart_tool/` 与 `android/.gradle/`）

> 注：以上三次命令在容器内运行，分别在修复 `SleepAudioService.kt:377` 的 `return@Thread` 之前跑过 `analyze` + `test`（Dart 代码零后续改动），修复后重跑了 `flutter build apk --debug` 与产物清理。

## 2. 架构与隔离门禁校验

- `python -B -X utf8 e2e/gates/check_architecture_and_isolation.py --root F:\chongwu\wt-app-08`：`GATE OK: 5/5 checks passed`（零 `prototype/` / 演示快进 / 越层引用 / 未授权 BLE、HealthKit、Health Connect 或定位权限）
- `python -B -X utf8 -m unittest discover -s e2e/gates -v`：`Ran 6 tests — OK`

## 3. PRD 用例覆盖矩阵（自动化层）

| 用例编号 | 覆盖位置 | 核心验证点 |
|---|---|---|
| `C01` | `sleep_audio_controller_test.dart`, `sleep_audio_widget_test.dart` | 默认 30 分钟待播；`02`「去听雨声」与 `04` 卡片文字仅进 `07` 不自动播放；`04` 圆键起播并进 `07`；确认启动后才建 `sessionId` |
| `C02` | `sleep_audio_controller_test.dart`, `sleep_audio_widget_test.dart` | `04`/`07` 共用状态与进度；`04` 圆键原地暂停/继续，暂停不计入时钟飘移，切 `05` 再回保持同 `sessionId` |
| `C03` | `sleep_audio_controller_test.dart`, `sleep_audio_widget_test.dart` | 空闲/结束直切不重置同档；活动会话改档弹窗确认，取消保持原态，确认结算旧段一次并切新档待播（含 `60:00` 显示） |
| `C04` | `sleep_audio_controller_test.dart` | 首次失败无 `sessionId`；加载取消拦截迟到 `ack` 并停声；恢复失败保留原 `sessionId` 与已确认秒数；旧 `generation` 回调丢弃 |
| `C05` | `sleep_audio_controller_test.dart` | 缓冲不推进进度；`299.9s` 不达标；末 `15s` 线性渐弱；定时结束与手动停止双向竞态均仅结算一次，静默结束 |
| `C06` | `sleep_audio_controller_test.dart` | 游客起播后登录不追记当前段且保持播放；播放中关保存再重开仍不追记（音轨不停）；切号/退出立即停播并清状态 |
| `C07` | `sleep_audio_controller_test.dart`, `sleep_audio_widget_test.dart` | 与 `WorkoutController` 独立时钟并行运行；`04` 播放中进 `06` 拉伸保持播放并显示独立听雨条；`B09` 结果页听雨调用 `openFromWorkoutResult()` 并返回 `04` |
| `C08` | `sleep_audio_controller_test.dart` | 授权快照异常重启直接收敛至 `ended(interrupted)` 且零自动发声；损坏快照丢弃不虚构时长；回前台按原生时钟校正不加墙钟时间 |
| `E07` | `sleep_audio_widget_test.dart` | `320×568` + `TextScaler.linear(1.6)` 下 `04`/`07`/改档弹窗/`06` 并行条零溢出 |

## 4. 远端 GitHub Actions CI 与 PR `#4` 合入实测

- **PR `#4` 合入**：[PR #4](https://github.com/nieshengkang/mochi-fit-sleep/pull/4) 已于 `2026-12-20` 合入 `origin/develop`（合入提交 `2527c7f`，对应分支提交 `e6f9cc2`）；
- **PR 路径实测（Run `#50498199828` · 提交 `e6f9cc2`）**：[运行记录](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/50498199828) **全绿**：`changes`（`pass`, `9s`）、`governance-check`（`pass`, `8s`）、`architecture-and-isolation-gates`（`pass`, `9s`）、`backend`（`skipping`）、`frontend-ios-unsigned`（`macos-latest` Xcode 编译 `AppDelegate.swift` + `Info.plist`，`pass`, `3m8s`）、`frontend-android`（`pass`, `4m14s`）与 `ci-summary`（`pass`, `4s`）；
- **`develop` `push` 路径（Run `#50587285124` · 提交 `2527c7f`）**：归档时运行中（待核对完成状态）；
- **状态结论**：代码实现、`C01–C08` 自动化测试与双端无签名编译 CI 已通过，归档为 **`REVIEW`**，待物理真机完成 `Q01` / `C09` / `C10` 后再转 `DONE`。

## 5. 未在本地/CI 执行的项与风险边界（Anti-Fake 显式声明）

- **`C09` / `C10` 与 `Q01` 物理真机验证尚未执行**（`Q01` 保持 `OPEN`，UI 后台锁屏连续播放承诺保持 `fail-closed`）：
  - iOS 与 Android 原生 App 真机 15 / 30 / 60 分钟前台、退回 `04`、锁屏实际停声误差 `≤ 5s` 与末 `15s` 实际听感渐弱；
  - 真实来电、系统闹钟/语音助手抢占音频焦点、蓝牙/有线耳机断开防外放、断网缓冲与各厂商省电杀后台策略；
  - Android 13+ 系统级通知权限拒绝后的真机锁屏通知表现（已实现不崩溃与诚实文案提示，待真机核验）；
- **真实登录与同步保存（`APP-09`/`10`/`11`/`12`）**：当前仅在本地生成与 `OpenAPI` 对齐的结算快照并给出诚实未保存/待接入提示，不写入远端服务、不开放 `a03_result_exception`。

## 6. 回滚方案

- 仅涉及 `frontend/` 客户端与本验证文档，无后端接口或数据库变更；如需回滚直接 `revert` 本 PR 合并提交即可。
