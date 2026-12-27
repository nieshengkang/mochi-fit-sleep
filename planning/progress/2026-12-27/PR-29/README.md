# PR #29 合并与验证记录

[#29](https://github.com/nieshengkang/mochi-fit-sleep/pull/29) 已合入 `develop`，合并提交 [959dae9](https://github.com/nieshengkang/mochi-fit-sleep/commit/959dae967af69e74c5a403754daa62b97d8a2527) 的[全量 CI 7/7](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52057787153) 通过。本次归档覆盖前一轮 #27、#28 的顺序合并证据。已核对 `git log --first-parent --merges origin/develop` 中的 #1 至 #29。未向 main 发布。

## 已合入的基线

| 核对项 | 结果 |
|---|---|
| PR 受检提交 | [910b717](https://github.com/nieshengkang/mochi-fit-sleep/commit/910b7179320e871e6d1029f3882ca058248c608b)，[文档路径检查 3/3](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52054829069)，5 个条件作业跳过 |
| 合并 | 北京时间 2026-12-27 12:37:46，父提交 3ba77c0 和 910b717，合并文件树与受检提交相同 |
| 合并后全量 CI | 北京时间 2026-12-27 12:43:51 结束，尝试 1 次。develop 的 push 触发，PR 专用 changes 按[工作流](../../../../.github/workflows/ci.yml)跳过 |

| 作业 | GitHub Actions |
|---|---|
| backend | [通过](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52057787153/job/160963517416) |
| governance-check | [通过](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52057787153/job/160963517587) |
| frontend-ios-unsigned | [通过](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52057787153/job/160963517606) |
| app-integration | [通过](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52057787153/job/160963517607) |
| frontend-android | [通过](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52057787153/job/160963517625) |
| architecture-and-isolation-gates | [通过](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52057787153/job/160963517704) |
| ci-summary | [通过](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52057787153/job/160965367073) |

合并后作业日志确认，后端 73 项通过，隔离联调 20 项通过。Android 调试包与测试签名 AOT 包、iOS 无签名包均已构建，仍需正式签名及物理真机验收。

## 待合入的开发分支

[#30](https://github.com/nieshengkang/mochi-fit-sleep/pull/30)（[f833518](https://github.com/nieshengkang/mochi-fit-sleep/commit/f8335182b8e761fc6598bed0e4827dd93ca50016)，[PR CI 8/8 通过](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52059596298)） 尚未合入。[专题测试与复验命令](https://github.com/nieshengkang/mochi-fit-sleep/blob/f8335182b8e761fc6598bed0e4827dd93ca50016/planning/progress/2026-12-27/offline-acceptance/README.md) · [晨记跨设备并发裁决申请](https://github.com/nieshengkang/mochi-fit-sleep/blob/f8335182b8e761fc6598bed0e4827dd93ca50016/planning/ccr/CCR-20261227-APP-13-journal-identity.md)。以下结果只属于该分支。

- 后端 76/76、Flutter 静态分析无问题及 152/152、隔离联调 20/20，15 张表 111 行在独立库恢复。测试中音频、设备时钟、安全存储和第三方身份使用替身。未做真机验收。
- 三类写入断网后重启恢复，原号重试、取消补偿、撤回回滚和换号隔离均已覆盖。助眠暂停、续播中断和过期快照，日期格式和范围均补充回归。跨设备替换记录与写入之间仍需服务端原子校验。
- 六项台账仅更新证据。11 DONE、2 REVIEW、2 BLOCKED、另有 1 项候选。APP-08、APP-16 仍待真机及外部验收。APP-05/06 受 GH 阻断。APP-15 候选的[六组设备](../../2026-12-18/p1-app/device-matrix.csv)均为 NOT_RUN。

## 证据指纹复核清单

实时画布原有 13 份证据与首次采集指纹不同。下表逐项核对 #29 基线的最后一次主线修改，并标出 #30 相对该基线的变化。全部文件可定位。修改历史和 CI 不能替代人工复核，保留原指纹及“待复核”标记。

| 文件 | 最近一次合入 develop | #30 是否再改动 |
|---|---|---|
| [.github/workflows/ci.yml](https://github.com/nieshengkang/mochi-fit-sleep/blob/959dae967af69e74c5a403754daa62b97d8a2527/.github/workflows/ci.yml) | [#25 · dda21ea](https://github.com/nieshengkang/mochi-fit-sleep/pull/25) | 否 |
| [WORK_STATE.md](https://github.com/nieshengkang/mochi-fit-sleep/blob/959dae967af69e74c5a403754daa62b97d8a2527/WORK_STATE.md) | [#29 · 959dae9](https://github.com/nieshengkang/mochi-fit-sleep/pull/29) | 否 |
| [backend/app/auth_service.py](https://github.com/nieshengkang/mochi-fit-sleep/blob/959dae967af69e74c5a403754daa62b97d8a2527/backend/app/auth_service.py) | [#28 · 3ba77c0](https://github.com/nieshengkang/mochi-fit-sleep/pull/28) | 否 |
| [backend/app/main.py](https://github.com/nieshengkang/mochi-fit-sleep/blob/959dae967af69e74c5a403754daa62b97d8a2527/backend/app/main.py) | [#25 · dda21ea](https://github.com/nieshengkang/mochi-fit-sleep/pull/25) | 否 |
| [backend/tests/test_activity_wardrobe_app11.py](https://github.com/nieshengkang/mochi-fit-sleep/blob/959dae967af69e74c5a403754daa62b97d8a2527/backend/tests/test_activity_wardrobe_app11.py) | [#28 · 3ba77c0](https://github.com/nieshengkang/mochi-fit-sleep/pull/28) | 是 |
| [frontend/lib/app/mochi_app.dart](https://github.com/nieshengkang/mochi-fit-sleep/blob/959dae967af69e74c5a403754daa62b97d8a2527/frontend/lib/app/mochi_app.dart) | [#21 · 9323ce3](https://github.com/nieshengkang/mochi-fit-sleep/pull/21) | 是 |
| [frontend/lib/core/audio/sleep_audio_controller.dart](https://github.com/nieshengkang/mochi-fit-sleep/blob/959dae967af69e74c5a403754daa62b97d8a2527/frontend/lib/core/audio/sleep_audio_controller.dart) | [#28 · 3ba77c0](https://github.com/nieshengkang/mochi-fit-sleep/pull/28) | 是 |
| [frontend/lib/core/session/session_auth_state.dart](https://github.com/nieshengkang/mochi-fit-sleep/blob/959dae967af69e74c5a403754daa62b97d8a2527/frontend/lib/core/session/session_auth_state.dart) | [#28 · 3ba77c0](https://github.com/nieshengkang/mochi-fit-sleep/pull/28) | 否 |
| [frontend/lib/features/sleep/sleep_report_preview_page.dart](https://github.com/nieshengkang/mochi-fit-sleep/blob/959dae967af69e74c5a403754daa62b97d8a2527/frontend/lib/features/sleep/sleep_report_preview_page.dart) | [#17 · 0bb9272](https://github.com/nieshengkang/mochi-fit-sleep/pull/17) | 是 |
| [frontend/lib/features/wardrobe/wardrobe_preview_page.dart](https://github.com/nieshengkang/mochi-fit-sleep/blob/959dae967af69e74c5a403754daa62b97d8a2527/frontend/lib/features/wardrobe/wardrobe_preview_page.dart) | [#15 · 74540ca](https://github.com/nieshengkang/mochi-fit-sleep/pull/15) | 否 |
| [frontend/lib/features/workout/workout_controller.dart](https://github.com/nieshengkang/mochi-fit-sleep/blob/959dae967af69e74c5a403754daa62b97d8a2527/frontend/lib/features/workout/workout_controller.dart) | [#28 · 3ba77c0](https://github.com/nieshengkang/mochi-fit-sleep/pull/28) | 否 |
| [planning/BLOCKED_QUEUE.md](https://github.com/nieshengkang/mochi-fit-sleep/blob/959dae967af69e74c5a403754daa62b97d8a2527/planning/BLOCKED_QUEUE.md) | [#24 · 05002af](https://github.com/nieshengkang/mochi-fit-sleep/pull/24) | 否 |
| [planning/OPEN_DECISIONS.md](https://github.com/nieshengkang/mochi-fit-sleep/blob/959dae967af69e74c5a403754daa62b97d8a2527/planning/OPEN_DECISIONS.md) | [#29 · 959dae9](https://github.com/nieshengkang/mochi-fit-sleep/pull/29) | 否 |

[任务台账](../../../ISSUE_CATALOG.csv) · [交接提示词](AGENT_HANDOFF.md) · [研发全景](../../../../docs/diagram/煤球_AI研发文件全景.md)
