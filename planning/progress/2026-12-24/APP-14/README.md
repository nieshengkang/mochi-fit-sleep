# APP-14 实施与验证证据（晨记编辑与七日趋势）

- **日期**：2026-12-24
- **分支 / 基线**：`feat/APP-14-journal-trends`（基于 `origin/develop @ 0f18f47`）
- **依据决策**：用户已确认批准 `APP-14` `D1`～`D5` 推荐方案

## 1. 交付范围（零新增依赖、零后端/契约改动）

- **数据与控制器层（纯 Dart）**：
  - `frontend/lib/core/journal/journal_models.dart`：`JournalMood`、`JournalDraft`、`JournalConflictState`、`JournalActionOutcome`、`JournalSevenDayPoint`，以及 `journalBedDurationMinutes`、`journalAverageBedDurationMinutes`（严格排除 `null`）、`isJournalDayWithinRecent7Days`、`isJournalBedDurationOver16Hours`（`Q04` >16h 非阻断提醒阈值）等纯函数。
  - `frontend/lib/core/journal/mochi_journal_gateway.dart`：`MochiJournalGateway` 与纯 `dart:io` `HttpClient` 实现 `HttpMochiJournalGateway`（`MOCHI_API_BASE_URL` 未配置时保持 `503 AUTH_CHANNEL_DISABLED` `fail-closed`），完整对接 `PUT /api/v1/journals/{wakeDay}`、`POST /api/v1/journals/{journalId}/move`、`DELETE /api/v1/journals/{journalId}`。
  - `frontend/lib/core/journal/journal_controller.dart`：按账号隔离本地草稿（`mochi_journal_drafts_v1:<accountId>`）、游客草稿内存暂存（取消登录保留、登录后绝不自动上传）、编辑期间锁定 `wakeDay`（跨北京零点不漂移）、仅显式清空时发送 `clearTimes=true`（仅改感受省略时间字段）、`VERSION_CONFLICT` / `TARGET_DAY_OCCUPIED` / `RECORD_ALREADY_DELETED` 冲突保留草稿并展示服务端最新/目标快照、`saveEnabled=false` 与超 7 日记录仍支持删除且绝不收回 `star_trophy`。
- **界面与联动**：
  - `frontend/lib/features/sleep/journal_seven_day_strip.dart`：共享近七日醒来感受阶梯条（金 `睡得不错` / 蓝 `一般` / 紫 `没休息好`；缺失日期留空断开，绝不插值或填零）。
  - `frontend/lib/features/sleep/sleep_report_preview_page.dart`（`08 昨晚记录`）：7 日切换、锁定编辑日期提示、感受选择、可选入睡/醒来时间选择（支持 `D-7` 入睡时间跨日）、显式「清空时间」、>16h 非阻断温和提醒、冲突横幅（「刷新采用最新」/「保留草稿并重试提交」）、跨日移动、删除确认、有效卧床时长柱图与均值、昨晚 `[D-1 18:00, D 04:00)` 已确认拉伸与助眠回顾。
  - `frontend/lib/features/home/home_page.dart`（`02 今日`）：未登录点感受跳转 `01 登录/注册`（取消保留草稿）；已登录有授权时直接保存并刷新隐藏晨间提问；`昨晚记录` 双环卡展示已确认感受与卧床时长。
  - `frontend/lib/features/sleep/sleep_overview_page.dart`（`04 助眠总览`）：展示今日已确认晨记标题、昨晚确认回顾与真实七日阶梯条。
  - `frontend/lib/features/records/records_history_page.dart`（`05 -> 我的记录 -> 晨记`）：启用「编辑」（近 7 日）/「查看」（超 7 日只读）与「删除」（支持 `saveEnabled=false` 及超 7 日），移除旧只读占位文案。
  - `frontend/lib/app/mochi_app.dart`：注入 `journalGateway` / `journalController` 并接入 `AuthTransitionHook`（保持 `widget.onAuthTransition` 优先执行）。

## 2. 测试与构建验证（已实跑）

### 2.1 Docker Flutter 工具链（`mochi-flutter-builder:3.50.3` + `mochi_gradle_cache:/root/.gradle`）

执行命令：

```bash
docker run --rm -v "F:\chongwu-projects\wt-app-14\frontend:/app" -v "mochi_gradle_cache:/root/.gradle" -w /app mochi-flutter-builder:3.50.3 bash -lc "flutter pub get && flutter analyze && flutter test && flutter build apk --debug && ls -lh build/app/outputs/flutter-apk/app-debug.apk"
```

实测结果（exit code `0`）：

- `flutter pub get`：通过，无新增第三方依赖（`pubspec.yaml` / `pubspec.lock` 未改动）
- `flutter analyze`：**`No issues found! (ran in 21.0s)`**
- `flutter test`：**`54/54 All tests passed!`**（含新增 `journal_controller_test.dart` 与 `journal_ui_widget_test.dart`：回环 HTTP `PUT/POST move/DELETE`、未配置 URL `fail-closed`、`clearTimes` 语义、>16h 非阻断提醒、均值排除 `null`、`VERSION_CONFLICT` / `TARGET_DAY_OCCUPIED` 草稿保留、跨零点锁定 `wakeDay`、`saveEnabled=false` 超 7 日删除、账号切换清理、游客点感受跳 `01` 取消保留草稿、`02/04/05/08` 联动及 `320×568 @ 1.6x` 零溢出）
- `flutter build apk --debug`：**`✓ Built build/app/outputs/flutter-apk/app-debug.apk`（`153M`，Gradle `413.9s`）**

### 2.2 仓库级门禁

- `python -B -X utf8 e2e/gates/check_architecture_and_isolation.py`：`GATE OK: 5/5 checks passed`
- `python -B -X utf8 -m unittest discover -s e2e/gates -v`：`Ran 6 tests in 1.853s — OK`
- `python -B -X utf8 planning/progress/2026-12-18/p1-app/verify.py`：`Ran 5 tests in 0.010s — OK`（`16 tasks, DAG OK, 49/49 PRD IDs mapped`）
- `git diff --check 0f18f47`：通过（exit code `0`）

## 3. 未执行边界与说明

- 本次验证基于本地 stub + 回环 HTTP + 假时钟 + Docker Android Debug APK 构建；**真实后端联调、iOS 无签名编译（待 GitHub Actions `macos-latest` CI）及双端物理真机 QA 归属后续 `APP-16` / 真机验收**。
- 真实微信/Apple 凭据、SMTP、`Q02` 正式法律文本、`GH` BLE 穿戴与 `APP-08` 锁屏播放承诺继续保持 `fail-closed`。
