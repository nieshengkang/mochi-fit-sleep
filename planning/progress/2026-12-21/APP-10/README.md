# APP-10 · 客户端账号与隐私 交付与验收证据

- **任务编号**：`APP-10`（依赖 `APP-07` + `APP-08` + `APP-09`，依据 `CCR-20261218-APP-01`、`G0`、`CCR-20261220-APP-09`、`A02`、`A03`、`A04`、`E04`、`E06`、`Q02`）
- **开发分支与工作树**：`feat/APP-10-client-account-privacy`（基于 `origin/develop @ 074c281`，隔离工作树 `F:\chongwu\wt-app-10`）
- **日期**：`2026-12-21`
- **人工决策落地**：已全部按拍板的 **D1～D5** 推荐方案实现（自定义回跳 `mochifitsleep://auth/wechat-callback`、零第三方依赖双端原生安全存储 `AuthSecureStore`、原页状态保持的 `01 登录/注册` 弹层、未配置 `MOCHI_API_BASE_URL` 默认 `fail-closed`、脱敏主身份与注销受限 `statusToken` 进度追踪）。

---

## 1. 变更范围与零未授权依赖核查

- **允许范围严格合规**：全部变更仅限 `frontend/` 与 `planning/progress/2026-12-21/APP-10/`；**零触碰** `backend/`、`docs/`、主台账 `planning/ISSUE_CATALOG.csv`、`WORK_STATE.md`、手环验证目录及任何保护基线（`prototype/`、`assets/`、`产品形象ip/`、`图标精修版/`）。
- **零新增第三方依赖**：`frontend/pubspec.yaml` 与 `frontend/pubspec.lock` 保持零变更；网络层完全基于 Dart 标准库 `dart:io` `HttpClient` 实现，SHA-256 与 CSPRNG 基于标准库纯 Dart 实现，安全存储与系统回跳/iOS Apple 登录均通过零插件原生 `MethodChannel` / `EventChannel` 实现。

### 核心交付模块

| 模块 | 文件路径 | 核心职责 |
|---|---|---|
| 会话只读快照模型 | `frontend/lib/core/session/session_auth_state.dart` | 扩展 `ConsentSnapshotModel`、`WardrobeSummaryModel`、`DeletionRequestRecord`、`PendingWechatChallenge` 与 `SessionAuthState`（向后兼容 `APP-07/08`）。 |
| 密码学与配置/错误模型 | `frontend/lib/core/auth/mochi_sha256.dart`、`auth_models.dart` | 标准 SHA-256 hex64（`deviceBindingHash`）、CSPRNG `requestId`/`nonce`、19 个 OpenAPI 标准错误码人话映射与 `WechatCallbackLink` 解析。 |
| 隔离安全存储与原生桥接 | `frontend/lib/core/auth/auth_secure_store.dart`、`auth_platform_bridge.dart` | `com.mochi.fitsleep/secure_store`（Android `AndroidKeyStore` AES-GCM + 私有 `SharedPreferences`；iOS Keychain）与 `com.mochi.fitsleep/auth_links`、`com.mochi.fitsleep/apple_auth`；与本机主题键 `mochi_theme_preference_v1` 严格物理隔离。 |
| 协议网关与状态机 | `frontend/lib/core/auth/mochi_auth_gateway.dart`、`auth_controller.dart` | 完整对接 `openapi.yaml` 全部认证/会话/邮箱/微信挑战/Apple 兑换/授权/注销端点；实现 `503`/`429`/`409`/`401` 诚实反馈、重复回跳与过期防护、授权失败不改本机快照、退出/切号/改密/注销即时停音频并清账号缓存（`shouldBackfillGuestHistory == false`）。 |
| 双端原生配置与实现 | `frontend/android/app/src/main/AndroidManifest.xml`、`MainActivity.kt`、`AndroidSecureStoreHelper.kt`、`frontend/ios/Runner/Info.plist`、`AppDelegate.swift`、`SceneDelegate.swift` | 配置 `mochifitsleep://auth/wechat-callback` 深链、`INTERNET` 权限、AndroidKeyStore AES-GCM、iOS Keychain 与 `AuthenticationServices` Sign in with Apple 原生桥接。 |
| UI 界面与主路由接线 | `frontend/lib/features/auth/{auth_entry_page,account_security_page,data_privacy_page,deletion_status_page}.dart`、`profile_page.dart`、`sport_timer_page.dart`、`wardrobe_preview_page.dart`、`sleep_report_preview_page.dart`、`app/mochi_app.dart` | `01 登录/注册`（支持密码登录/注册/找回、微信一次性挑战待确认与取消、iOS 并列 Apple 登录）、`账号与安全`、`数据与隐私`（四层独立授权 + `saveEnabled` 开关）、`账号注销进度`；从 `05`/`06`/`08`/`09` 唤起 `01` 后取消严格原路返回并保留原页面状态；预留 `APP-12` `A03` 与同步队列 `AuthTransitionHook` 钩子。 |

---

## 2. 自动化测试与质量门禁实测结果

### 2.1 Docker 容器内 Flutter 全链验证（`mochi-flutter-builder:3.50.3`）

执行命令：

```bash
docker run --rm -v F:\chongwu\wt-app-10\frontend:/app -w /app mochi-flutter-builder:3.50.3 bash -lc \
  "flutter pub get && flutter analyze && flutter test && flutter build apk --debug && ls -lh build/app/outputs/flutter-apk/app-debug.apk"
```

精确结果：
- `flutter pub get`：通过（0 新增依赖）。
- `flutter analyze`：`No issues found! (ran in 15.6s)`。
- `flutter test`：**`00:10 +37: All tests passed!`**（原有 25 项回归全部通过 + 新增 12 项覆盖如下场景）：
  - `test/auth_http_gateway_and_crypto_test.dart`（3 项）：SHA-256 标准 FIPS 向量与 `RequestId` 格式、未配置 `MOCHI_API_BASE_URL` 默认 `fail-closed`（`503 AUTH_CHANNEL_DISABLED`）、基于本地 loopback `HttpServer` 的真实 HTTP/JSON + Bearer 鉴权 + `ErrorEnvelope` 解析。
  - `test/auth_controller_test.dart`（6 项）：密码注册默认 `saveEnabled=false` / `consentVersion=1` / `503` 通道关闭 / `409 POLICY_VERSION_MISMATCH` / 5 次失败 `429 AUTH_ACCOUNT_LOCKED`、恢复邮箱绑定验证与密码找回、微信挑战稳定 `deviceBindingHash` / 过期 / 取消 / 重复回跳防护 / 换号清缓存停音频保主题、授权开关失败不改写快照与撤回成功立即清理恢复快照、iOS Apple 登录与 `401 SESSION_INVALID` 全局失效收敛停音频保主题、`DELETE` 确认注销清除 `sessionToken` + 受限 `statusToken` 轮询进度与清理回游客态。
  - `test/auth_ui_widget_test.dart`（3 项）：游客直达 `02 今日` 且从 `09 煤球装扮` 唤起 `01` 取消后保留已选装扮（含 iOS 展示 / Android 隐藏 Apple 入口）、注册 → 默认关保存 → 开关授权 → 听雨中提交注销停音频保主题 → 受限令牌刷新进度 → 清除回游客态全流程、以及 `320×568` @ `1.6x` 字体缩放下全部 4 个新页面无溢出（`E07`）。
- `flutter build apk --debug`：`✓ Built build/app/outputs/flutter-apk/app-debug.apk`（`153M`；验证完毕后已清理容器在 `frontend/` 下生成的 `build/`、`.dart_tool/`、`android/.gradle/` 以保持工作树干净）。

### 2.2 仓库级架构隔离、门禁单测与规划校验

| 检查项 | 精确命令 | 实测结果 |
|---|---|---|
| 架构与发布隔离门禁 | `python -B -X utf8 e2e/gates/check_architecture_and_isolation.py` | `GATE OK: 5/5 checks passed`（退出码 `0`） |
| 门禁正负例单测 | `python -B -X utf8 -m unittest discover -s e2e/gates -v` | `Ran 6 tests ... OK`（退出码 `0`） |
| 规划与 PRD 映射校验 | `python -B -X utf8 planning/progress/2026-12-18/p1-app/verify.py` | `Ran 5 tests ... OK`（`16 tasks, DAG OK, 49/49 PRD IDs mapped`，退出码 `0`） |

---

## 3. 未执行项与发布前边界声明（诚实标注）

以下项目在当前离线/无正式线上资质环境下**尚未在物理真机执行**，不得宣称已通过真机线上验收：

1. **iOS 无签名编译（`flutter build ios --no-codesign`）**：本机为 Windows，无 macOS/Xcode；`AppDelegate.swift` / `SceneDelegate.swift` / `Info.plist` 将在提 PR 后由 GitHub Actions `macos-latest` 作业实跑验证。
2. **真实微信开放平台/小程序回跳与真实 Apple 登录线上凭据（`GI`）**：后端 `MOCHI_AUTH_WECHAT_ENABLED` / `MOCHI_AUTH_APPLE_ENABLED` / `MOCHI_EMAIL_DELIVERY_ENABLED` 及客户端微信拉起能力均保持 `fail-closed`；本卡已验证完整协议层、深链解析与防重放逻辑，真实跨 App 拉起与真机 Keychain/KeyStore 回归待取得正式资质与双端真机后实测。
3. **`A03` 结果页单条运动云端上传与 `09` 衣橱保存联调**：本卡已完成游客态唤起 `01` 与原页无损回流，并预留 `AuthTransitionHook`；具体 `POST /api/v1/workouts`（`sourceEntry="a03_result_exception"`）与 `PUT /api/v1/me/wardrobe/equipped` 联调留待下游 `APP-12` 接入。
4. **`APP-08` 物理真机 `Q01 / C09 / C10`**：`kBackgroundPlaybackPromiseEnabled = false` 保持不变，不宣称锁屏连续播放已通过真机验收。
5. **`Q02` 正式法务条款与运营主体**：客户端默认读取可配置 `MOCHI_POLICY_VERSION`（隔离占位 `draft-v0.1-isolated`），待法务定稿后通过配置更新。

---

## 4. 回滚方案

- 本卡为纯客户端增量功能分支（未改动数据库、后端契约、共享台账与第三方依赖锁），如需回滚直接 `git revert` 本分支提交即可无损恢复至 `074c281`；
- 线上灰度阶段如任一认证通道异常，服务端关闭对应 `MOCHI_AUTH_*` / `MOCHI_EMAIL_DELIVERY_ENABLED` 环境变量即可立即触发客户端 `503 AUTH_CHANNEL_DISABLED` 诚实降级回游客体验。

---

## 5. Code Review 修复与复验记录（2026-12-24）

针对 `b23ec31` 的代码审查发现 4 项问题并完成修复与回归验证：

1. **`AuthEntryPage` 微信回跳成功后自动关闭（P1）**：监听 `AuthController` 状态变化，记录 `_initialAccountId` 与 `_sawPendingWechat`，当异步微信深链回调登录成功切换至新账号时通过 `addPostFrameCallback` 单次触发 `onAuthenticated()` 返回原页面；密码登录/注册与 Apple 登录统一改走 `_notifyAuthenticatedOnce()` 防止重复 pop。
2. **冷启动深链竞态修复（P2）**：`AuthController` 抽出幂等 `_hydratePersistedState()` 与 `_storageHydrationFuture` / `_storageHydrated` 门闩；`handleIncomingAuthUri()` 在未完成存储水合前自动等待持久化 `PendingWechatChallenge` 加载完毕，避免 `EventChannel` 先于 `initialize()` 到达时误报找不到确认单。
3. **iOS 原生桥接与 Keychain 原子写入（P1 / P2）**：`MochiAppleSignInBridge` 显式持有 `activeController: ASAuthorizationController?` 并在两个委托回调中清空；`MochiKeychainStoreBridge.write` 改为先 `SecItemUpdate`、仅在 `errSecItemNotFound` 时 `SecItemAdd`，避免新值写入失败前误删旧凭据。
4. **`SceneDelegate.swift` EOF 多余空行清理（P2）**：移除文件末尾多余空行，使 `git diff --check 074c281` 退出码归 `0`。

新增回归测试与复验结果（`mochi-flutter-builder:3.50.3`）：
- `flutter pub get`：通过（0 新增依赖）。
- `flutter analyze`：`No issues found! (ran in 25.5s)`。
- `flutter test`：**`00:18 +39: All tests passed!`**（原有 37 项 + 新增 `WeChat deep-link callback automatically closes AuthEntryPage...` 与 `cold-start incomingAuthUri before initialize hydrates persisted WeChat challenge first` 2 项）。
- `flutter build apk --debug`（挂载缓存卷 `mochi_gradle_cache:/root/.gradle`）：`✓ Built build/app/outputs/flutter-apk/app-debug.apk`（`153M`，exit `0`）。
- 仓库级门禁：`check_architecture_and_isolation.py` `GATE OK: 5/5 checks passed`、`unittest discover -s e2e/gates -v` `Ran 6 tests ... OK`、`verify.py` `Ran 5 tests ... OK`（`16 tasks, DAG OK, 49/49 PRD IDs mapped`）、`git diff --check 074c281` exit `0`。
