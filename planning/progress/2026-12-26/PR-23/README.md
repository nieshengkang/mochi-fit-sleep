# PR #23 合并与全量 CI 记录

2026-12-26 22:35:27（北京时间），[PR #23](https://github.com/nieshengkang/mochi-fit-sleep/pull/23) 从 `codex/swarm-acceptance` 合入 `develop`。[合并提交](https://github.com/nieshengkang/mochi-fit-sleep/commit/0ad9ccae5853621b2472237f02931232e6223e47) 的父提交为 [#22](https://github.com/nieshengkang/mochi-fit-sleep/pull/22) 的 `d5906e9` 和本轮受检的 `b9a52d7`。`git diff --exit-code b9a52d7 0ad9cca` 无差异。第一父链已核对 #1～#23，`main` 保持 `257d60b`。未发布。

## 合并前后两次验证

- [PR CI #51958253425](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/51958253425/attempts/2) 在头提交 `b9a52d7857365190cbf95b8de909a82f146fa300` 上 8/8 通过。首次 macOS 作业未分配到托管运行器，取消后在同一提交重跑。确认全部检查成功后按受检提交合并。
- [合并后全量 CI #51962061178](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/51962061178) 由 `develop` 的 `push` 触发，SHA 为 `0ad9ccae5853621b2472237f02931232e6223e47`。7 个执行作业全部通过。[工作流](../../../../.github/workflows/ci.yml) 的 `changes` 只用于 PR 路径筛选，合并推送按设计跳过。下表列出所有执行作业。

| 作业与日志 | 结果 | 核验范围 |
|---|---|---|
| [governance-check](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/51962061178/job/160657333219) | 通过 | 治理文件和冲突标记，`python -B -X utf8 planning/progress/2026-12-18/p1-app/verify.py` 5/5，需求映射 49/49 |
| [architecture-and-isolation-gates](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/51962061178/job/160657333495) | 通过 | 架构与隔离检查 5/5，门禁正负例 6/6，移动包扫描测试 24/24，设备证据预审 9/9 |
| [app-integration](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/51962061178/job/160657333428) | 通过 | 契约与关闭项 5/5，隔离 MySQL 8.4.13、迁移回退、FastAPI、Dart 网关与 Flutter 队列联调 16/16 |
| [backend](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/51962061178/job/160657333525) | 通过 | 校验 Compose，`uv sync --frozen`，`uv run pytest -v` 38 项通过，2 条警告 |
| [frontend-android](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/51962061178/job/160657333567) | 通过 | `flutter analyze` 无问题，`flutter test` 105/105，Debug 与 Release 配置 APK 均为 Android Debug 签名，扫描及 Java 合成回放通过 |
| [frontend-ios-unsigned](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/51962061178/job/160657333626) | 通过 | `flutter build ios --no-codesign`、iPhoneOS 应用扫描与 Swift 合成回放 9/9 |
| [ci-summary](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/51962061178/job/160660364289) | 通过 | 汇总本次 push 的必跑作业，检查跳过项和未执行范围 |

[本地复现步骤与命令](../APP-16-recovery/README.md) · [HTTP 联调](../APP-16-recovery/http.json) · [契约检查](../APP-16-recovery/contracts.json) · [接续提示词](AGENT_HANDOFF.md)

## 任务状态与未测边界

[主台账](../../../ISSUE_CATALOG.csv) 共 15 项正式任务，11 DONE、2 REVIEW、2 BLOCKED，另有 1 项候选。计入候选为 11/16（68.8%）。本轮只补充证据，不调整状态。

- **APP-08、APP-16 待验收**。暂停时长接近 300 秒、末帧、切号和撤回回执丢失已回归。测试采用固定时钟和内存凭据存储。锁屏连续播放、来电及耳机中断、弱网、系统重启、Keychain/KeyStore、蓝牙关闭、读屏、最低系统、正式音源和发行签名仍待验收。参见[双端音频验收表](../../2026-12-20/APP-08/device-test-sheet.md)。
- **APP-05/06 仍受 GH 阻断，APP-15 仍为候选**。Swift 与 Java 仅作合成回放。[六组预审](../APP-15/README.md)均为 NOT_RUN，实机 0/6，开放 0/6。待设备、地区、固件、同意和阈值签核。
- **外部接入**。[微信、Apple 和邮件端口](../../../../backend/app/ports.py)保留未配置实现，仍需接入真实服务并完成外部联调。Q02、Q05、Q06 等[待决事项](../../../OPEN_DECISIONS.md)状态保持不变。没有生产开关、API、数据库结构或事件变更。

## 风险和回滚

新增的 `revocationAttempt` 与 `pendingRevocation` 是可选本地字段。若两处存储都无法写入且无法清理旧副本，只能保证当前进程阻止上传。回退客户端前先核实撤回结果并清理相关测试队列，避免旧版本使用新操作号重试。本次文档归档可以单独回退，不影响 #23 代码与原始验证记录。
