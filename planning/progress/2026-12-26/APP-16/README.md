# 运动、助眠与记录同步联合回归

2026-12-26 · 基于 `origin/develop@cea0d61`，分支 `codex/swarm-app-delivery`，客户端提交 `fddadf3`。隔离自动化结果不能替代物理真机、合规审批或发行签名。

## 范围与风险

| 任务 | 本轮覆盖 | 未验证部分 |
|---|---|---|
| APP-05 / 06 / 15 | 独立 Swift 与 Java 测试工程的合成帧、断连和权限事件、分段统计、桥接回执差异。[六组预审](../APP-15/README.md) | GH 未签核。六组实机均未运行，未开启 BLE、健康平台或数据上传 |
| APP-08 | 15/30/60 分钟虚拟时间、最后 15 秒渐弱、暂停、缓冲、中断、取消后迟到事件、授权与旧进度。Android 按实际播放帧计时，取消绑定后不得重新起播 | 现有合成测试音源及后台承诺开关不变。正式授权音源、双端锁屏、来电与拔耳机仍待 [Q01/C09/C10](../../2026-12-20/APP-08/device-test-sheet.md) |
| APP-07 / 12 联动 | 自动归零、前台恢复、手动结束走同一结算入口，合格且已授权才自动提交。游客当前结果主动补存仍受 A03 限制。切号、撤回与延迟写入不能重绑账号 | 设备安全存储和系统重启仍待实测 |
| APP-16 | [28 个业务操作与开关扫描](contracts.json)、[真实 HTTP 与迁移回退](http.json)、APK 权限与包内容检查工具 | 微信、Apple、邮件真实凭据、法务、统计审批、系统下限、读屏与真实发行包待验证。微信小程序特有行为另验 |

本机运动、助眠恢复快照增加可选 `consentVersion`。旧快照只允许同账号在已授权情况下本地处理，不追传。不同授权版本的快照会清除。队列写盘与清理按顺序执行，主题、运动和睡眠共享的临时文件同样串行写入。无 API、Schema、事件、权限、生产开关、依赖锁或受保护的产品资产变更。

## 实际执行

在仓库根目录执行，后端使用 Python 3.13 和隔离 MySQL 8.4.9。客户端使用容器内 Flutter 3.50.3、Dart 3.14.3、JDK 17。镜像索引曾解析出 material_ui 1.13.0，最终回归按仓库锁文件中的 SHA-256 校验镜像归档并使用 1.14.0，未改锁文件。

| 验证 | 结果 |
|---|---|
| 架构与隔离、正负例、任务依赖 | 5/5、6/6、5/5，49/49 个 PRD 编号有映射 |
| 后端全套测试 | 38 passed，1 条 Starlette TestClient 对 httpx 的弃用提示 |
| APP-16 契约与源码扫描 | 5/5 |
| 双账号、迁移、Dart 网关与 Flutter 队列 | 16/16。数据库 14 表 → 0 → 14，外部认证通道保持关闭 |
| Flutter | analyze 无问题，77/77 测试通过，含新增 23 项 |
| 手环独立离线实验 | Linux Swift 5.10.1 Debug、Release 各 9/9，Java 8 严格编译与 3072 种标志/长度组合通过。六次合成通知，原生有效 4 次，故意只确认 3 次。两端匿名 JSON 逐字段相同 |
| 六组预审、APK 扫描器单测 | 9/9、10/10。检查工具成功不代表放行 |
| Android 构建与实际 APK 扫描 | [Debug](apk-debug.json) 及 [Release 配置](apk-release.json) 都通过。后者为 AOT、不可调试。两者均用 Android Debug 测试证书签名，不能用于发行 |

联调走真实 FastAPI、Uvicorn、MySQL、客户端三个 HTTP 网关和 Flutter 同步控制器。测试代理在服务端返回 200 后丢弃首次响应，重新创建控制器并从真实临时文件恢复，确认两次请求使用相同操作号，服务端仅有一条 300 秒记录。再阻断写入并撤回授权，确认队列丢弃，删除不收回奖杯，第二个账号无旧记录。固定测试时钟和内存凭据存储仅供此用例，未模拟手机系统安全能力。

## 复验命令

```powershell
python -B -X utf8 e2e/gates/check_architecture_and_isolation.py
python -B -X utf8 -m unittest discover -s e2e/gates -v
python -B -X utf8 planning/progress/2026-12-18/p1-app/verify.py
python -B -X utf8 e2e/ble/android/verify.py
python -B -X utf8 planning/progress/2026-12-26/APP-15/review.py
python -B -X utf8 -m unittest discover -s planning/progress/2026-12-26/APP-15 -v
python -B -X utf8 -m unittest e2e.app.test_inspect_apk -v
Set-Location backend
uv sync --frozen
uv run --frozen pytest -v
uv run --frozen python -B -X utf8 ../e2e/app/verify_contracts_and_release.py
uv run --frozen python -B -X utf8 ../e2e/app/test_dual_account_e2e.py --dart docker --queue
```

最后一项需要 Docker Desktop 可通过 host.docker.internal 访问宿主回环、已有 mochi-flutter-builder:3.50.3 镜像和预热的 mochi_swarm_pub 缓存卷。也可以在有 Flutter SDK 的宿主将 `--dart docker` 改为 `--dart local`。不传参数时仅运行原有 Python 用例。隔离数据库始终仅监听本地回环。

在 Flutter 工程副本内执行以下命令。

```sh
flutter pub get --offline --enforce-lockfile
flutter analyze --no-pub
flutter test --no-pub --reporter expanded
flutter build apk --debug --no-pub
flutter build apk --release --no-pub
```

将两个 APK 导出到仓库忽略的 `tmp/delivery/`，在根目录执行如下检查。AAPT 检查合并清单、SDK 24/35、5 项系统权限、AndroidX 签名级应用私有权限、非导出媒体服务。apksigner 校验测试签名，ZIP 检查 Flutter 产物形态和特定标记。标记扫描不替代发行审计。两个测试包均未配置线上 API 地址。

```powershell
python -B -X utf8 e2e/app/inspect_apk.py tmp/delivery/app-debug.apk --variant debug --docker-image mochi-flutter-builder:3.50.3
python -B -X utf8 e2e/app/inspect_apk.py tmp/delivery/app-release.apk --variant release --docker-image mochi-flutter-builder:3.50.3
```

Swift 工程以只读方式挂载到 /src，编译输出位于临时目录。Linux 工具链只验证可移植逻辑。

```sh
swift test --package-path /src --scratch-path /tmp/quick-hrs
swift test -c release -Xswiftc -warnings-as-errors --package-path /src --scratch-path /tmp/quick-hrs
swift run --package-path /src --scratch-path /tmp/quick-hrs ios-hrs-replay
```

## 回滚与状态

未合并时可直接保留原开发分支。需要回滚时先撤销验收脚本和证据，再撤销客户端修复和独立验证工程。旧客户端不校验新增授权版本，回退测试前须清除测试设备上的旧运动和助眠恢复快照。无服务端数据迁移或用户数据删除步骤。APP-08、APP-16 保持 REVIEW，APP-05/06 保持 BLOCKED，APP-15 保留候选状态。
