# 离线晨记、助眠中断与日期边界回归

基线为 [#29 合入后的 develop](https://github.com/nieshengkang/mochi-fit-sleep/commit/959dae967af69e74c5a403754daa62b97d8a2527)。三人分工覆盖 Flutter 队列和 HTTP 联调、播放计时和显示层、后端校验与独立复核。以下为专题分支的隔离验证记录。

## 场景与结果

| 对应验收点 | 实际执行与结果 |
|---|---|
| E03 | 在本机代理断开拉伸、助眠、晨记三次写入，重新实例化控制器及文件存储后恢复联网，重复同步两轮。断网时三项待同步、无奖杯、无夜间事实。联网后拉伸与助眠各 300 秒，晨记版本 1，奖杯解锁。另在服务已成功时切断回执，重启后复用相同请求，记录没有重复。 |
| E04 | 已确认「一般」，离线改「睡得不错」，本机显示待同步。撤回立即冻结并丢弃改动。撤回回执丢失后再次启动，只允许重试撤回。编辑和跨日移动均可回到原值。 |
| E05、E06 | 取消新增先核历史。未送达时不重发，丢回执且匹配原操作时按原 ID 和版本补偿删除。删除后的迟到历史不可回填。换号清理队列。版本相同但 ID 已变的编辑停止重试。 |
| 02、04、05、08 | Widget 验证待同步预览、总数、重试与取消入口、跨日锁定、关闭保存提示和回滚。应用在启动、回前台以及有积压的前台状态重试，退避从 30 秒增至 5 分钟。未提交草稿不会转成自动上传。 |
| C04、C05、C08 | 受控音频引擎复现续播中断误计时、暂停查询超时丢帧、已结算或未来起播快照恢复。先后复现 5 和 2 条失败，修复后五个相关测试文件 59/59。 |
| 北京时间与跨年 | HTTP 回归先复现全角日期触发 MySQL 1267，改用 ASCII 日键校验并拦截超出可表示范围的日期运算。新增跨年移日、撤回后删除和同日重建回归。 |

[隔离联调数据](operations.json) 来自回环 FastAPI、MySQL 8.4.13、Dart HTTP 网关、Flutter 真实文件队列和独立恢复实例。时钟、安全存储、音频引擎和第三方通道为测试替身，断网和丢回执通过本机代理注入。20 个顶层用例中既有队列用例增加了上述断言。首页 96 次读取仅为隔离冒烟测试。

## 复验

后端用 Python 3.13.14、独立临时 MySQL 8.4.9 和冻结依赖运行。Flutter 3.50.3 使用本地 mochi-flutter-builder:3.50.3 镜像，只读挂载前端并复制至容器内执行。联调使用隔离的 MySQL 8.4 容器，禁止连接现有业务库。以下命令从仓库根开始。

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

| 检查 | 结果 |
|---|---|
| 后端 | 76/76，有既有 Starlette TestClient 对 httpx 的弃用提示 |
| Flutter | 静态分析无问题，152/152 |
| 迁移、HTTP、Dart、Flutter 队列、恢复 | 20/20，恢复 15 张表共 111 行 |
| 规划、架构、门禁正负例 | 5/5、5/5、6/6 |
| 移动包与音源工具、设备证据规则 | 27/27、9/9 |
| 契约与发布隔离 | 5/5，匹配 28 个业务操作 |

## 待验收与回退

[晨记并发裁决申请](../../../ccr/CCR-20261227-APP-13-journal-identity.md) 记录预检后跨端同日重建、原操作只读查询等剩余风险。现行 API、Schema、事件和功能开关均未改变。现有账号草稿存储增加提交快照及取消标志，不存令牌。回退应先核对并处理待同步数据，再整体回退本专题并重跑门禁。旧客户端不识别新队列，不能承诺回退后自动恢复。

APP-08、APP-16 仍为 REVIEW，APP-05/06 仍为 BLOCKED，APP-15 为候选。物理真机、系统杀进程、后台、平台登录、真实邮件、正式签名、授权音源、设备能力及法务等外部条件保留待验收。未发布。
