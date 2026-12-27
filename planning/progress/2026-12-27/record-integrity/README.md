# 授权、记录取消与晨记移日回归

基线为 [#32 合并提交 b3bbecc](https://github.com/nieshengkang/mochi-fit-sleep/commit/b3bbeccd669504e48c946a165ba4eb26f44d4ae1)。四个智能体分别处理授权校验、恢复快照、离线队列和晨记冲突与集成。以下为开发分支的验证结果。

## 复现与结果

| 场景 | 故障与回归证据 |
|---|---|
| 保存授权 | 在独立 MySQL 复现字符串 `"yes"` 获得 200 并开启保存。修复后非法布尔值、非正整数版本、显式空版本返回 400，不改授权、不占原操作号。合法请求可省略可选版本。 |
| 运动与助眠 | 延迟落盘在撤回后复活、覆盖下一笔运动，同毫秒编号冲突、已结算或时间不可能的恢复快照均先复现再修复。16 条新增边界回归。 |
| E04 | 回执丢失时本机立即冻结保存。运动、助眠可以继续，恢复文件清除。前台刷新、重新实例化和重新授权不将冻结中的活动自动入队。 |
| E03、E05、E06 | 按入队时间重试，切换账号停止旧批次。取消后持久化删除操作号，重启只重试删除。删除已确认后拒收旧统计、旧写入结果。测试覆盖缓存写入失败、撤回与迟到的拒绝回包。 |
| 晨记 | 复现移动冲突变成原日更新、无草稿无法重试、移走后旧日期仍有快照、删除旧编号误清新草稿。按原目标移动，保护同日替换项。刷新到新版本、删除冲突、原记录被移走时不提供覆盖重试。控件测试核对目标日期文案。 |

## 回环联调

[运行数据](operations.json) 来自 FastAPI、MySQL 8.4.13、Dart 网关、Flutter 文件存储和独立恢复实例。以下断言加入现有 `FLUTTER-queue-restart`，顶层总数仍为 20。

1. 在控制器外更新同一条晨记至 v2，使用旧 v1 移动得到 409。按用户选择重试，原 ID 出现在目标日、版本为 v3，旧日为空，未发送额外原日 PUT。
2. 对运动和助眠分别丢弃提交新增、删除成功后的响应。检查两条记录曾落库。重建控制器后仅按各自原删除请求号再次删除，历史为空，统计归零。
3. 在代理中暂扣原运动 POST，客户端断线后取消，先收到 DELETE 404 并保留待核实。关闭控制器再放行原写入，确认 200。重启后使用同号 DELETE 获得 200，没有新的 POST，历史和统计为空。

测试使用受控时间、内存安全存储、音频引擎替身及本机故障注入。控制器重建未覆盖系统杀进程、系统重启、两台物理设备并发或真实弱网。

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
| 后端 | 77/77，有既有 Starlette TestClient 对 httpx 的弃用提示 |
| Flutter | 静态分析无问题，200/200 |
| 迁移、HTTP、Dart、Flutter 队列、恢复 | 20/20，恢复 15 张表共 123 行 |
| 规划、架构、门禁正负例 | 5/5、5/5、6/6 |
| 移动包与音源工具、设备证据规则 | 27/27、9/9 |
| 契约与发布隔离 | 5/5，匹配 28 个业务操作 |

## 边界与回退

- 没有变更 API 字段、数据库、事件和开关。现有客户端队列增加可选的 `cancelRequestId`，不记录令牌。旧版本不识别取消意图，降级前逐项核实并处理待取消记录，避免旧客户端重发新增。整体回退该专题后重新执行以上检查。
- 持续 404、跨设备同日删除再建与并发提交仍需服务端裁决。参见[运动和助眠的原子取消](../../../ccr/CCR-20261227-APP-11-activity-cancellation.md)和[晨记身份与版本](../../../ccr/CCR-20261227-APP-13-journal-identity.md)。
- APP-08、APP-16 仍为 REVIEW，APP-05/06 仍为 BLOCKED，APP-15 为候选。真机、授权音源、真实登录及邮件、正式签名、设备及法务等继续待验收，未发布。
