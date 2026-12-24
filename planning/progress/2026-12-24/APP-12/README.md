# APP-12 · 记录同步与结果展示 交付与验收证据

- **任务编号**：`APP-12`（依赖 `APP-10` + `APP-11`，依据 `A03`、`B05`、`B06`、`B08`、`B11`、`C06`、`E01`、`E02`、`E03`、`E04`、`E05`、`E06`）
- **开发分支与工作树**：`feat/APP-12-record-sync-results`（基于 `origin/develop @ 5acd0c1`，隔离工作树 `F:\chongwu-projects\wt-app-12`）
- **日期**：`2026-12-24`
- **人工决策落地**：已严格按确认的 **D1～D5** 推荐方案实现：
  - `D1`：零新增第三方依赖，沿用 `dart:io` `HttpClient` + `LocalKeyValueStore` 按 `accountId` 命名空间隔离持久化待传队列与只读缓存（与本机主题键 `mochi_theme_preference_v1` 物理分离）；
  - `D2`：`A03` 游客结果页登录后若 `saveEnabled == false`，返回当前 `06` 结果页并弹窗确认开启授权后再仅上传当前这一条有效运动（`sourceEntry: "a03_result_exception"`，复用原 `workoutId` 与 `requestId`）；遇 `403 CONSENT_DISABLED (details.reason == "a03_limit_exceeded")` 诚实提示额度已用完且停止重试；
  - `D3`：`E04` 关闭 `saveEnabled` 前提示待同步损失，确认后先冻结待传队列并阻断一切业务上传，再调用 `PUT /api/v1/me/consent`；撤回失败保持冻结且仅提供「重试撤回保存授权」，成功后清空队列并解除冻结，仍可查看与删除已确认历史；
  - `D4`：`05 -> 我的记录` 交付「待同步队列」独立分区及「运动」「助眠」「晨记（只读）」游标分页与单条删除（不收回 `star_trophy`）；`09 煤球装扮` 接入 `PUT /api/v1/me/wardrobe/equipped`（独立于 `saveEnabled`）；晨记编辑/移日/7 天趋势留待 `APP-14`；
  - `D5`：`05 我的`「累计运动」零契约变更，按 `records/history?category=workouts&limit=50` 首屏派生，`hasMore == false` 显示 `N 次`、`hasMore == true` 诚实显示 `50+ 次`。

---

## 1. 变更范围与零未授权依赖核查

- **允许范围合规**：全部变更仅限 `frontend/lib/`、`frontend/test/` 与 `planning/progress/2026-12-24/APP-12/`；**零触碰** `pubspec.yaml`、`pubspec.lock`、`backend/`、`docs/`、主台账 `planning/ISSUE_CATALOG.csv`、`WORK_STATE.md`、`e2e/` 及任何保护基线目录（`prototype/`、`assets/`、`产品形象ip/`、`图标精修版/`）。
- **零新增第三方依赖**：网络层完全基于 `dart:io` `HttpClient` 实现。

### 核心交付模块

| 模块 | 文件路径 | 核心职责 |
|---|---|---|
| 记录同步模型与网关 | `frontend/lib/core/sync/records_models.dart`、`mochi_records_gateway.dart` | OpenAPI 3.1.0 全部 8 条 `APP-11` 活动/助眠/汇总/周统计/历史分页/衣橱 DTO 与 `dart:io` `HttpClient` 网关（支持 `DELETE` JSON 载荷，未配置 `MOCHI_API_BASE_URL` 默认 `fail-closed`）。 |
| 同步队列与状态机 | `frontend/lib/core/sync/records_sync_controller.dart` | `_epoch` 跨账号隔离防串号、账号命名空间持久化、墓碑优先防复活（`E05`）、`E04` 撤回冻结与仅重试撤回、`A03` 单条运动幂等保存与配额阻断、助眠静默入队、衣橱独立保存（解锁奖杯不自动穿戴）、`D5` 累计运动口径。 |
| 核心层最小挂钩 | `auth_controller.dart`、`sleep_audio_models.dart`、`sleep_audio_controller.dart`、`workout_models.dart`、`workout_controller.dart`、`mochi_surfaces.dart` | 新增 `applyWardrobeSnapshot`、`onSessionSettled` 静默结算回调、`WorkoutEndReason`/`endedAtUtc`/`saveEligibleAtStart` 及 `MochiGoldPillButton.onTap` 可空禁用态。 |
| UI 接线与新页面 | `records_history_page.dart`（新）、`wardrobe_preview_page.dart`、`data_privacy_page.dart`、`sport_timer_page.dart`、`profile_page.dart`、`home_page.dart`、`sport_page.dart`、`sleep_overview_page.dart`、`mochi_app.dart` | 交付 `05 -> 我的记录`（待同步队列、撤回冻结卡、运动/助眠/只读晨记分页、确认删除）、`09` 装扮保存、`06` `A03` 授权与保存结果、`03` 本周打卡与明细删除、`02` 今日确认汇总、`04` 夜间确认回顾；修正 `MochiFitSleepApp._handleAuthTransition` 回调顺序先于后台刷新。 |
| 测试与夹具 | `test/helpers/stub_records_gateway.dart`、`test/records_sync_controller_test.dart`、`test/records_ui_widget_test.dart` | 覆盖 `HttpMochiRecordsGateway` 回环 HTTP/DELETE、离线重启续传、幂等 `requestId` 复用、`A03` 配额上限、`E04` 冻结与重试撤回、`E05` 墓碑防复活、`E06` 切号丢弃旧回包、`E02` 奖杯不自动穿戴与衣橱独立保存、`D5` `50+` 口径及 `320×568 @ 1.6x` 无溢出。 |

---

## 2. 自动化测试与质量门禁实测结果

### 2.1 Docker 容器 Flutter 全链验证（`mochi-flutter-builder:3.50.3` + `mochi_gradle_cache:/root/.gradle`）

```bash
flutter pub get && flutter analyze && flutter test && flutter build apk --debug && ls -lh build/app/outputs/flutter-apk/app-debug.apk
```

- `flutter pub get`：通过（0 新增依赖）。
- `flutter analyze`：`No issues found! (ran in 23.3s)`。
- `flutter test`：**`00:24 +46: All tests passed!`**（原有 39 项回归全过 + 新增 7 项 `APP-12` 测试全过）。
- `flutter build apk --debug`：`✓ Built build/app/outputs/flutter-apk/app-debug.apk`（`153M`，Gradle `447.1s`，exit `0`）。

### 2.2 仓库级门禁

| 检查项 | 精确命令 | 结果 |
|---|---|---|
| 架构与发布隔离门禁 | `python -B -X utf8 e2e/gates/check_architecture_and_isolation.py` | `GATE OK: 5/5 checks passed for F:\chongwu-projects\wt-app-12` |
| 门禁正负例单测 | `python -B -X utf8 -m unittest discover -s e2e/gates -v` | `Ran 6 tests ... OK` |
| 规划与 PRD 映射校验 | `python -B -X utf8 planning/progress/2026-12-18/p1-app/verify.py` | `Ran 5 tests ... OK`（`16 tasks, DAG OK, 49/49 PRD IDs mapped`） |
| 空白/冲突检查 | `git diff --check 5acd0c1` | exit `0` |

---

## 3. 未执行项与 fail-closed 边界声明

1. **iOS 无签名编译（`flutter build ios --no-codesign`）**：本机为 Windows，无 macOS/Xcode；将在创建 PR 后由 GitHub Actions `macos-latest` 作业实跑验证。
2. **真实后端联调与双端物理真机弱网/重启验证（`Q03` / `E03`–`E06`）**：当前通过纯内存 `StubMochiRecordsGateway` 与本地回环 `HttpServer` 完成协议与状态机自动化验证；未在真实线上服务及双端物理真机上执行弱网断连实测。
3. **晨记编辑、跨日原子移动与 7 日趋势**：按 `D4` 仅展示服务端只读晨记列表，完整交互留待下游 `APP-14`。
4. **外部开关保持关闭**：真实微信/Apple 线上凭据、真实 SMTP、`Q02` 法务定稿、`APP-08` 真机锁屏承诺与 `GH` 手环能力继续保持 `fail-closed`。

---

## 4. 回滚方案

- 纯客户端增量变更（零修改 `pubspec.*`、后端代码与数据库迁移），如需回退直接 `git revert` 本分支合并提交即可无损恢复至 `5acd0c1`。
