# V1 四批次隔离验证

基于 [PR #24](https://github.com/nieshengkang/mochi-fit-sleep/pull/24) 合并提交 `05002af`。[该提交的全量 CI](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/51968078558) 与本分支 PR 检查分别取证。所有命令均针对隔离环境。真实通道、生产清理、正式签名、采集、埋点和发布均未开启。

## 运行记录

- [PR #25 的首轮 CI](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/51969306738)在 `f0e6cef` 执行 8/8 通过，含 Flutter 108 项、iOS 无签名构建、Android 双调试签名包和第三个临时证书签名包。该临时证书仅用于验证签名配置和摘要绑定流程。最终头提交结果以 [PR 检查](https://github.com/nieshengkang/mochi-fit-sleep/pull/25/checks) 为准。
- 本地后端 67/67（Starlette、Pydantic 各一条依赖提示）。本地以临时项目和回环随机端口执行 Compose 部署，迁移完成后就绪返回 200，停 MySQL 后存活返回 200、就绪返回 503，重启 MySQL 后就绪恢复 200。已清理本轮临时容器和卷。
- `ab01f3c` 将发行客户端 API 限定为 HTTPS，拒绝携带用户信息、查询串或片段的基础地址，禁止账号、同步和晨记网关自动重定向。开发测试保留本地 HTTP。新增配置和真实本地 HTTP 重定向回归。Flutter 全量 110/110 通过，静态分析无问题。移动包与音源测试 27/27，架构 5/5、单测 6/6、契约 5/5、规划 5/5。
- 微信服务端适配器实现小程序换码。现有 App 的原生微信拉起仍关闭，需通过资质确认后对接开放平台 SDK、确认页和真机回跳，不能只填凭据即视为已接通。

## 1 · 账号与外部服务

- [三种适配器和测试边界](../../../../backend/PROVIDERS.md)。使用受信库校验本地签发的 Apple 测试令牌，模拟官方公钥和微信换码响应，回环 TLS SMTP 验证真实协议。发信失败回滚，保留前一有效令牌。真实通道、回跳与账号资质待联调。
- [注销事务演练](../../../../backend/DELETION_REHEARSAL.md)。受理、处理和完成分离。测试库验证失败回滚、幂等重试、账号隔离和清理后旧凭据失效。保留最小状态记录供核验。Q02 保留范围与时限未定，禁止接入真实调度。
- 新增可选配置及 PyJWT 依赖见上述文档与锁文件。未变更 API、事件或数据库结构。同步 SMTP 仍有响应时差及邮件已送达而数据库提交失败的风险。Apple 跨实例重放保护仍需评审。

## 2 · 隔离与恢复

在 `backend/` 运行以下命令。Docker 模式使用本机已存在的 Flutter 3.50.3 构建镜像及 pub 缓存，CI 使用已安装 SDK 的 `--dart local`。

```sh
uv sync --frozen
uv run --frozen pytest -v --tb=short
uv run --frozen python -B -X utf8 ../e2e/app/verify_contracts_and_release.py
uv run --frozen python -B -X utf8 ../e2e/app/test_dual_account_e2e.py --mysql-docker --operations --dart docker --queue
```

[本机 18 项联调记录](operations.json)包含 MySQL 8.4.13、迁移 14 → 0 → 14、FastAPI、Dart、Flutter 文件队列和丢回执重试。固定时钟和内存凭据存储为测试替身。新增两项检查。

- 对同一已登录用户读取首页汇总，1、4、8 并发各 32 次，逐条核对响应。P95 分别为 23.1、151.7、192.2 ms。该样本只适合本机回归，不定义线上容量或 SLA。
- 在无并发写入的测试阶段，以单事务导出到内存并还原至第二个全新临时 MySQL 容器。核对包括 Alembic 版本表在内的 15 表、77 行数据。结束移除本轮容器，不保留原始数据。未在任何共享数据库操作。

## 3 · 移动端与部署

- 在 Flutter 3.50.3 执行 `flutter analyze --no-pub`、`flutter test --no-pub --reporter expanded --concurrency=3`。三组新增用例覆盖 320×568、390×844、768×1024，白天和夜间、字号 1.0 与 1.6、导航可点击性及播放器返回后暂停和继续的语义。使用测试音频引擎。屏幕阅读器和原生后台仍待实测。
- Android 默认仍用调试签名。设置 `ORG_GRADLE_PROJECT_mochiSigning=distribution` 后必须从隔离环境注入仓库外的 `MOCHI_KEYSTORE`、`MOCHI_KEY_ALIAS`、`MOCHI_STORE_PASSWORD`、`MOCHI_KEY_PASSWORD`。缺配置则构建失败。CI 用当次新建的一天有效测试证书演练，并用 `inspect_apk.py --variant release --certificate-sha256` 绑定证书摘要。即使验证通过也不签发生产就绪结论。iOS 继续无签名检查。
- 待取得正式授权音源后，使用 `python e2e/app/check_audio_source.py <文件.wav> --sha256 <授权方确认的摘要>` 预检。当前循环规格为单声道 22050 Hz、16 位 PCM、6 秒。检查完整性、静音、削波和首尾跳变。音源不入库，工具不自动替换素材。接入后仍须听审、真机测试和版权核验。
- CI 使用独立 Compose 项目构建非 root API，迁移测试库后验证进程存活与数据库就绪。停止 MySQL 时要求健康接口仍可用、就绪返回 503，恢复 MySQL 后重试就绪探针。访问日志关闭，数据库日志隐藏绑定值。仅清理本次 CI 的临时卷。故障时先按日志定位，核对脱敏结果，禁止在共享实例运行停库演练。

## 4 · 交叉审查与回退

```sh
python -B -X utf8 planning/progress/2026-12-18/p1-app/verify.py
python -B -X utf8 e2e/gates/check_architecture_and_isolation.py
python -B -X utf8 -m unittest discover -s e2e/gates
python -B -X utf8 -m unittest e2e.app.test_inspect_apk e2e.app.test_inspect_ios e2e.app.test_audio_source
```

核对 PRD 49 个编号、API 28 个业务操作及发布隔离规则。编号覆盖不代表逐条验收。APP-08/16 保持 REVIEW，APP-05/06 保持 BLOCKED，APP-15 仍为候选。六组实机均 NOT_RUN。法务 Q02、埋点 Q05 和最低系统 Q06 保持待确认。回滚先保持通道关闭，再按提交逆序撤回代码与配置，重建上一版本镜像。没有新数据库迁移。测试库清理只能在合成数据上演练。
