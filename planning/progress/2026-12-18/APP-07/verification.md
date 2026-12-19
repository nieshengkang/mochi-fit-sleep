# APP-07 验证记录 · 游客首页与运动计时

- **日期**：2026-12-18
- **分支 / Worktree**：`feat/APP-07-guest-home-workout-timer`（`F:\chongwu\wt-app-07`）
- **开发范围**：
  - `frontend/pubspec.yaml` 与 `frontend/assets/images/`（仅打包所需的 24 个 `.webp` 视觉素材，源 `assets/` 未改动）；
  - `frontend/lib/core/`：北京时间（UTC+8）与自然周工具（`beijing_clock.dart`）、设备本地存储抽象与文件持久化（`local_kv_store.dart`）、会话授权只读边界（`session_auth_state.dart`）、昼夜双主题令牌与本机主题控制器（`mochi_theme.dart`、`theme_controller.dart`）、图片失败兜底与诚实边界提示弹窗（`mochi_asset_image.dart`）；
  - `frontend/lib/features/`：主题面板（`theme_mode_sheet.dart`）、`02 今日` 时段优先级解析与交互（`home_slot_resolver.dart`、`home_controller.dart`、`home_page.dart`）、`03 运动`（`sport_page.dart`）、`06 运动计时与结果` 互斥/毫秒累计/1.5s 长按防误触/返回确认/异常恢复（`workout_models.dart`、`workout_controller.dart`、`sport_timer_page.dart`）、`04 助眠总览`、`07 助眠播放器`、`08 昨晚记录`、`05 我的` 与 `09 煤球装扮` 游客可访问路由页；
  - `frontend/test/`：`fake_clock.dart`、`beijing_clock_and_home_slot_test.dart`、`workout_controller_test.dart`、`theme_controller_test.dart`、`widget_test.dart`。

## 1. Docker 容器实测结果（`mochi-flutter-builder:3.50.3` / `Flutter 3.50.3` / `Dart 3.14.3`）

```powershell
docker run --rm -v "F:\chongwu\wt-app-07\frontend:/workspace" -v mochi_gradle_cache:/root/.gradle -w /workspace mochi-flutter-builder:3.50.3 sh -c "set -e; mkdir -p /root/.gradle/init.d; cp /workspace/docker/gradle-init-mirrors.gradle /root/.gradle/init.d/mirrors.gradle; flutter pub get; flutter analyze; flutter test; flutter build apk --debug; ls -lh build/app/outputs/flutter-apk/app-debug.apk; rm -rf build .dart_tool android/.gradle"
```

- `flutter analyze`：**`No issues found! (ran in 17.9s)`**
- `flutter test`：**`00:08 +17: All tests passed!`**（覆盖 `beijing_clock_and_home_slot_test.dart`、`workout_controller_test.dart`、`theme_controller_test.dart` 与 `widget_test.dart` 共 17 项用例）
- `flutter build apk --debug`：**`✓ Built build/app/outputs/flutter-apk/app-debug.apk`**（耗时 `379.0s`，APK 实测 **`152M`**；验证后已清理 `build/`、`.dart_tool/` 与 `android/.gradle/`）

## 2. 架构与隔离门禁校验

```powershell
python -B -X utf8 e2e/gates/check_architecture_and_isolation.py --root "F:\chongwu\wt-app-07"
python -B -X utf8 -m unittest discover -s e2e/gates -v
git -C "F:\chongwu\wt-app-07" diff --exit-code 257d60b HEAD -- prototype assets 产品形象ip 图标精修版 docs/01-prd/01-PRD-煤球运动睡眠助手-v1.0.md
```

- **门禁检查**：`GATE OK: 5/5 checks passed for F:\chongwu\wt-app-07`（零 `prototype/` / 演示快进 / 越层引用 / 未授权 BLE 或健康定位权限）；
- **门禁单测**：`Ran 6 tests in 1.114s — OK`；
- **保护基线差异**：退出码 `0`（零差异）。

## 3. PRD 验收用例覆盖矩阵

| 用例编号 | 覆盖层（单测 / Widget） | 核心验证点 |
|---|---|---|
| `A01` | `widget_test.dart` | 首屏直达 `02 今日`，游客无拦截访问 `03 运动`、`04 助眠`、`05 我的` 与 `09 煤球装扮` |
| `A05` | `beijing_clock_and_home_slot_test.dart`, `widget_test.dart` | 北京时间 `03:59`/`04:00`/`11:59`/`12:00`/`14:00`/`18:00` 问候与主卡优先级、跳过次日重置 |
| `B01` | `workout_controller_test.dart`, `widget_test.dart` | 同时间互斥仅一条活动、`跳绳` 初始 `15:00`/`00:00`、从 `02`/`03`/`04` 进入返回各自来源 |
| `B02` | `workout_controller_test.dart` | `299.9s` 不可保存；`299.6s + 120s 暂停 + 0.5s` 精确相加为 `300s` |
| `B03` | `widget_test.dart` | 短点提示、按 `1s` 松开不结算、滑出取消、失焦/切后台取消、连续按满 `1.5s` 结算一次 |
| `B04` | `widget_test.dart` | 返回弹出确认并立即暂停（等待 60s 不计入），继续恢复原态、确认结束进结算 |
| `B07` | `workout_controller_test.dart`, `widget_test.dart` | 正常后台封顶至计划时长；授权杀进程重启按最后确认值恢复暂停弹窗且零整夜累加；游客/异号拒恢复 |
| `B09` | `widget_test.dart` | 从 `04` 开始拉伸结束后点「听一会儿雨声」进 `07` 再返回回到 `04`；结果页点击登录保存仅提示未开通、无虚假保存 |
| `B10` | `widget_test.dart` | 第三行左「力量训练」(`20:00`) 与右「壶铃训练」(`10:00`)，暂停不扣时 |
| `E07` | `widget_test.dart` | `320×568` 逻辑小屏 + `1.6x` 字体缩放下首页/计时/主题面板零溢出、图裂兜底不挡交互 |
| `E09` | `theme_controller_test.dart` | 自动昼夜在 `05:59`/`06:00`/`17:59`/`18:00` 准确切换；手选固定主题锁定不变 |
| `E10` | `theme_controller_test.dart`, `widget_test.dart` | 本机独立文件持久化（不依赖登录）、计时中途切主题不中断计时、写盘失败仍切外观并弹出 `本次已切换，未能保存主题偏好` |

## 4. 远端 GitHub Actions 全量 CI 与 PR `#2` 合入实测

- **PR `#2` 合入**：[PR #2](https://github.com/nieshengkang/mochi-fit-sleep/pull/2) 已于 `2026-12-19T11:36:33Z` 合入 `origin/develop`（合入提交 `2ec6c7e`，含游客首页/运动计时实现与 1:1 App 概念昼夜视觉稿复刻）；
- **PR 路径实测（Run `#50466614023` · 提交 `64564a0`）**：[运行记录](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/50466614023) `completed` / **`success`**；
- **`develop` `push` 路径实测（Run `#50482565084` · 提交 `2ec6c7e`）**：[运行记录](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/50482565084) 于 `2026-12-19T11:41:04Z` 完成，**全绿**：`changes`（`skipped`，符合 `push develop` 全量执行规则）、`governance-check`、`architecture-and-isolation-gates`、`backend`、`frontend-android`、`frontend-ios-unsigned`（`macos-latest` `flutter build ios --no-codesign`）与 `ci-summary` 均为 **`success`**；
- **归档结论**：`APP-07` 代码实现、自动化测试与双端无签名编译 CI 均已获实证通过，归档为 **`DONE`**；物理真机验收留待后续真机阶段。

## 5. 未在本地/CI 执行的项（Anti-Fake 显式边界）

- **物理真机小屏大字与无障碍读屏（TalkBack / VoiceOver）实机操作 walkthrough 尚未在真机完成**：当前 `E07` 由 `320×568` + `TextScaler.linear(1.6)` + `Semantics` 树自动化覆盖，真机手势与读屏体验留待真机排期补齐；
- **真实登录与个人记录保存（`APP-09`/`10`）、真实音频引擎与锁屏（`APP-08`）、BLE 心率/消耗（`APP-05`/`06`）**继续保持未接入与关闭状态，结果页及晨记点击明确给出诚实边界提示，无虚假保存与虚假打卡。
