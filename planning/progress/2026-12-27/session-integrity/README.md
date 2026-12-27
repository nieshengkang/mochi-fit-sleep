# APP-16 · 账号会话与并发写入回归

基于 [develop@5d3a2d1](https://github.com/nieshengkang/mochi-fit-sleep/commit/5d3a2d1e0b3be552986bb11cfdb47f61e8ea3dff) 的分支验证，覆盖 [PRD E06](../../../../docs/01-prd/01-PRD-煤球运动睡眠助手-v1.0.md)、[双端裁决 §2.2](../../../../docs/01-prd/10-双端App与手环边界人工裁决补充-v1.0.md)、[契约 18、19 与 T8](../../../../docs/04-api/01-SESSION-RECORDS-Contract-v1.0.md) 和 [锁顺序 §1.4](../../../../docs/03-database/01-SCHEMA-会话与核心记录-v1.0.md)。不变更产品规则、API、Schema、事件、默认开关或任务状态。

## 复现和修复

| 场景 | 原行为和验证结果 |
|---|---|
| 改密、注销清理与登录交错 | 慢哈希验证结束时，凭据可能已被另一事务替换或删除。登录按授权、账号、凭据顺序加锁并再次核对，仅当前凭据允许签发会话。 |
| 撤回或退出与业务写入交错 | 早先的查询快照可能遮蔽已提交的退出或幂等结果。以会话查询开始的相关写事务局部使用 READ COMMITTED，等待授权锁后刷新会话。双连接测试验证旧运动请求被拒绝，无记录或奖励落库，连接归还后隔离级别还原。 |
| 同一平台身份并发首次登录 | 用身份验证替身及独立 MySQL 连接复现 500。仅指定的外部身份唯一键冲突返回可重试 503。事务回滚后重新验证，最终只有一个账号与一条映射。 |
| 运动和助眠到期 | 过去同账号重登可能把旧运动结算到新会话。运动同时校验前后会话。两类记录在本地写入中到期时停止发送，已经合法入队的记录保留请求号，重试前重新核对账号与授权版本。 |
| 同一账号重新登录 | 旧请求迟到的 401 曾误清新登录。记录、晨记按发起请求的会话判断失效。当前会话的 401 仍触发清理，合法成功回执仍按原规则处理。 |
| 跨账号切换 | 在 `2402d58` 的旧客户端上运行 [336486d 增加的测试](../../../../e2e/app/live_queue_test.dart)，延迟账号 A 的改密成功回执，待 B 登录再送达，B 随即被登出。修复后核验 B 身份、授权与奖杯，重建控制器后再次确认。另测绑定邮箱、验证、重置密码、退出和注销回包迟到时不修改新账号。 |

## 隔离联调

[运行结果](operations.json) 使用临时 MySQL 8.4、回环 FastAPI、实际 Dart HTTP 网关及 Flutter 文件队列。测试时间、安全存储和第三方身份均由测试环境提供，断网、丢回执、回包延迟及并发交错由测试控制。未使用真实用户数据。

- [HTTP](../../../../e2e/app/test_dual_account_e2e.py) 同一授权撤回请求并发提交四次，收到相同快照，版本只加一。同一请求号改写内容返回 409，服务端状态不变。
- [Dart](../../../../e2e/app/live_gateways.dart) 同一账号两个有效会话，改密后分别核对发起方读取、另一方修改授权均被拒绝，旧密码失效，新密码登录后授权版本未变。
- [Flutter](../../../../e2e/app/live_queue_test.dart) 模拟离线积压两条运动，另一个会话改密。首次重试收到 401，第二条没有发出。清理会话、队列和缓存，重新登录后没有误传或授奖。另测跨账号迟到回执。
- 数据库迁移 14 → 0 → 14，96 次首页读取及独立实例逐行恢复仅验证隔离环境的正确性，不能据此承诺线上容量。

## 复验命令

在仓库根执行，后端测试使用临时独立 MySQL 8.4，确保未配置指向现存数据库的测试连接。联调在 Docker Desktop 使用本地镜像 mysql:8.4、mochi-flutter-builder:3.50.3 和已预热的 mochi_swarm_pub。CI 有对应 Flutter SDK 时将 `--dart docker` 换为 `--dart local`。

```sh
python -B -X utf8 planning/progress/2026-12-18/p1-app/verify.py
python -B -X utf8 e2e/gates/check_architecture_and_isolation.py
python -B -X utf8 -m unittest discover -s e2e/gates
python -B -X utf8 -m unittest e2e.app.test_inspect_apk e2e.app.test_inspect_ios e2e.app.test_audio_source
python -B -X utf8 -m unittest discover -s planning/progress/2026-12-26/APP-15
cd backend
uv sync --frozen
uv run --frozen pytest -v --tb=short --show-capture=no
uv run --frozen python -B -X utf8 ../e2e/app/verify_contracts_and_release.py
uv run --frozen python -B -X utf8 ../e2e/app/test_dual_account_e2e.py --mysql-docker --operations --dart docker --queue
cd ../frontend
flutter pub get --offline --enforce-lockfile
flutter analyze --no-pub
flutter test --no-pub --reporter expanded
```

本机测试对应代码 [d2df693](https://github.com/nieshengkang/mochi-fit-sleep/commit/d2df693ac8f4e90856767ecfce79c7d9f1b38819)，只读挂载前端目录并在容器内副本执行 Flutter 3.50.3 命令。

| 检查 | 结果 |
|---|---|
| 后端 | 73/73 |
| Flutter | 分析无问题，128/128 |
| 迁移、HTTP、Dart、Flutter 队列、恢复 | 20/20，恢复 15 张表共 87 行 |
| 规划、架构、门禁正负例 | 5/5、5/5、6/6 |
| 移动包与音源检查工具、设备证据规则 | 27/27、9/9 |
| 契约与发布隔离 | 5/5，匹配 28 个业务操作 |

后端单测与集成测试使用独立 MySQL 8.4.9，保留 Starlette TestClient/httpx 弃用及 Pydantic authorization 别名两项提示。HTTP 联调使用 MySQL 8.4.13。

## 验收与回退

APP-08 和 APP-16 仍为 REVIEW，APP-05/06 仍为 BLOCKED，APP-15 仍为候选，六组设备均未测。双端系统中断、后台、原生安全存储、读屏、正式签名、授权音源、微信与 Apple 平台、真实邮件、法务及生产环境仍待外部条件。未触发上线。若需回退，按提交逆序撤回本专题，保持外部开关关闭，复跑原有回归。无数据库迁移。
