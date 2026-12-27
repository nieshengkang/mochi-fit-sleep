# PR #32 合并与验证记录

[#32](https://github.com/nieshengkang/mochi-fit-sleep/pull/32) 已合入 `develop`，合并提交 [b3bbecc](https://github.com/nieshengkang/mochi-fit-sleep/commit/b3bbeccd669504e48c946a165ba4eb26f44d4ae1) 的[全量 CI 7/7](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52066428770) 通过。本次归档覆盖前一轮 #31、#30 的顺序合并证据。已核对 `git log --first-parent --merges origin/develop` 中的 #1 至 #32。未向 main 发布。

## 已合入的基线

| 核对项 | 结果 |
|---|---|
| PR 受检提交 | [35bc0ca](https://github.com/nieshengkang/mochi-fit-sleep/commit/35bc0ca22cbe79c88e1bed38ea2a9752e5d2a922)，[文档路径检查 3/3](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52066088095)，5 个条件作业跳过 |
| 合并 | 北京时间 2026-12-27 14:04:02，父提交 4f234c3 和 35bc0ca，合并文件树与受检提交相同 |
| 合并后全量 CI | 北京时间 2026-12-27 14:12:17 结束，尝试 1 次。develop 的 push 触发，PR 专用 changes 按[工作流](../../../../.github/workflows/ci.yml)跳过 |

| 作业 | GitHub Actions |
|---|---|
| frontend-android | [通过](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52066428770/job/160990987830) |
| frontend-ios-unsigned | [通过](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52066428770/job/160990987984) |
| app-integration | [通过](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52066428770/job/160990987993) |
| architecture-and-isolation-gates | [通过](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52066428770/job/160990988021) |
| governance-check | [通过](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52066428770/job/160990988125) |
| backend | [通过](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52066428770/job/160990988188) |
| ci-summary | [通过](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52066428770/job/160993582643) |

#32 为文档归档，合并后仍按 push 运行了 Android、iOS 无签名、后端、应用联调、架构隔离、治理及汇总。合并后作业日志显示后端 76/76、Flutter 152/152、隔离联调 20/20。对应的已合入专题见[离线联调与回归](../offline-acceptance/README.md)。未取得签名发行和物理真机证据。

## 待合入的开发分支

[#33](https://github.com/nieshengkang/mochi-fit-sleep/pull/33)（[fb9ec5c](https://github.com/nieshengkang/mochi-fit-sleep/commit/fb9ec5c55285717bb1c9685e096d119ce5e025d6)，[PR CI 8/8 通过](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52068726960)） 尚未合入。[专题测试与复验命令](https://github.com/nieshengkang/mochi-fit-sleep/blob/fb9ec5c55285717bb1c9685e096d119ce5e025d6/planning/progress/2026-12-27/record-integrity/README.md)。以下结果只属于该分支。

- 后端 77/77、Flutter 200/200、隔离联调 20/20，15 张表 123 行在独立库恢复。时钟、安全存储、音频引擎和第三方通道使用替身。回环代理注入丢回执、迟到写入，核对删除操作号、历史及统计。
- GitHub 后端 CI 记录两条非阻断警告，分别涉及 Starlette TestClient 依赖弃用和并发用例中的 Pydantic payload 别名。本地只出现前一条。
- 客户端在保存撤回待确认时停止恢复写盘。服务端拒绝非布尔授权和非法版本。晨记版本冲突重试保留原移动目标，不覆盖已替换的记录。
- 运动和助眠取消后不再重发新增。服务端暂未找到原记录时仍显示待核实。[运动和助眠取消后的迟到写入](https://github.com/nieshengkang/mochi-fit-sleep/blob/fb9ec5c55285717bb1c9685e096d119ce5e025d6/planning/ccr/CCR-20261227-APP-11-activity-cancellation.md)与[跨设备晨记的身份核对](https://github.com/nieshengkang/mochi-fit-sleep/blob/fb9ec5c55285717bb1c9685e096d119ce5e025d6/planning/ccr/CCR-20261227-APP-13-journal-identity.md)待人工裁决，尚未改动契约。
- 九项台账仅更新证据。11 DONE、2 REVIEW、2 BLOCKED、另有 1 项候选。APP-08、APP-16 仍待真机及外部验收。APP-05/06 受 GH 阻断。APP-15 候选的[六组设备](../../2026-12-18/p1-app/device-matrix.csv)均为 NOT_RUN。

#33 的 PR 检查共 2 次尝试。首轮 GitHub 托管 macOS ARM64 运行器容量不足，未获得执行器，iOS 作业取消、汇总未通过。对同一提交重跑 iOS 与下游汇总，历次结果见[运行记录](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/52068726960/attempts/1)。

## 证据指纹复核清单

实时画布原有 14 份证据与首次采集指纹不同。下表逐项核对 #32 基线的最后一次主线修改，并标出 #33 相对该基线的变化。全部文件可定位。修改历史和 CI 不能替代人工复核，保留原指纹及“待复核”标记。

| 文件 | 最近一次合入 develop | #33 是否再改动 |
|---|---|---|
| [.github/workflows/ci.yml](https://github.com/nieshengkang/mochi-fit-sleep/blob/b3bbeccd669504e48c946a165ba4eb26f44d4ae1/.github/workflows/ci.yml) | [#25 · dda21ea](https://github.com/nieshengkang/mochi-fit-sleep/pull/25) | 否 |
| [WORK_STATE.md](https://github.com/nieshengkang/mochi-fit-sleep/blob/b3bbeccd669504e48c946a165ba4eb26f44d4ae1/WORK_STATE.md) | [#32 · b3bbecc](https://github.com/nieshengkang/mochi-fit-sleep/pull/32) | 否 |
| [backend/app/activity_service.py](https://github.com/nieshengkang/mochi-fit-sleep/blob/b3bbeccd669504e48c946a165ba4eb26f44d4ae1/backend/app/activity_service.py) | [#30 · 4f234c3](https://github.com/nieshengkang/mochi-fit-sleep/pull/30) | 否 |
| [backend/app/auth_service.py](https://github.com/nieshengkang/mochi-fit-sleep/blob/b3bbeccd669504e48c946a165ba4eb26f44d4ae1/backend/app/auth_service.py) | [#28 · 3ba77c0](https://github.com/nieshengkang/mochi-fit-sleep/pull/28) | 否 |
| [backend/app/main.py](https://github.com/nieshengkang/mochi-fit-sleep/blob/b3bbeccd669504e48c946a165ba4eb26f44d4ae1/backend/app/main.py) | [#25 · dda21ea](https://github.com/nieshengkang/mochi-fit-sleep/pull/25) | 否 |
| [backend/tests/test_activity_wardrobe_app11.py](https://github.com/nieshengkang/mochi-fit-sleep/blob/b3bbeccd669504e48c946a165ba4eb26f44d4ae1/backend/tests/test_activity_wardrobe_app11.py) | [#30 · 4f234c3](https://github.com/nieshengkang/mochi-fit-sleep/pull/30) | 是 |
| [frontend/lib/app/mochi_app.dart](https://github.com/nieshengkang/mochi-fit-sleep/blob/b3bbeccd669504e48c946a165ba4eb26f44d4ae1/frontend/lib/app/mochi_app.dart) | [#30 · 4f234c3](https://github.com/nieshengkang/mochi-fit-sleep/pull/30) | 是 |
| [frontend/lib/core/audio/sleep_audio_controller.dart](https://github.com/nieshengkang/mochi-fit-sleep/blob/b3bbeccd669504e48c946a165ba4eb26f44d4ae1/frontend/lib/core/audio/sleep_audio_controller.dart) | [#30 · 4f234c3](https://github.com/nieshengkang/mochi-fit-sleep/pull/30) | 是 |
| [frontend/lib/core/session/session_auth_state.dart](https://github.com/nieshengkang/mochi-fit-sleep/blob/b3bbeccd669504e48c946a165ba4eb26f44d4ae1/frontend/lib/core/session/session_auth_state.dart) | [#28 · 3ba77c0](https://github.com/nieshengkang/mochi-fit-sleep/pull/28) | 否 |
| [frontend/lib/features/sleep/sleep_report_preview_page.dart](https://github.com/nieshengkang/mochi-fit-sleep/blob/b3bbeccd669504e48c946a165ba4eb26f44d4ae1/frontend/lib/features/sleep/sleep_report_preview_page.dart) | [#30 · 4f234c3](https://github.com/nieshengkang/mochi-fit-sleep/pull/30) | 是 |
| [frontend/lib/features/wardrobe/wardrobe_preview_page.dart](https://github.com/nieshengkang/mochi-fit-sleep/blob/b3bbeccd669504e48c946a165ba4eb26f44d4ae1/frontend/lib/features/wardrobe/wardrobe_preview_page.dart) | [#15 · 74540ca](https://github.com/nieshengkang/mochi-fit-sleep/pull/15) | 否 |
| [frontend/lib/features/workout/workout_controller.dart](https://github.com/nieshengkang/mochi-fit-sleep/blob/b3bbeccd669504e48c946a165ba4eb26f44d4ae1/frontend/lib/features/workout/workout_controller.dart) | [#28 · 3ba77c0](https://github.com/nieshengkang/mochi-fit-sleep/pull/28) | 是 |
| [planning/BLOCKED_QUEUE.md](https://github.com/nieshengkang/mochi-fit-sleep/blob/b3bbeccd669504e48c946a165ba4eb26f44d4ae1/planning/BLOCKED_QUEUE.md) | [#24 · 05002af](https://github.com/nieshengkang/mochi-fit-sleep/pull/24) | 否 |
| [planning/OPEN_DECISIONS.md](https://github.com/nieshengkang/mochi-fit-sleep/blob/b3bbeccd669504e48c946a165ba4eb26f44d4ae1/planning/OPEN_DECISIONS.md) | [#32 · b3bbecc](https://github.com/nieshengkang/mochi-fit-sleep/pull/32) | 否 |

[任务台账](../../../ISSUE_CATALOG.csv) · [交接提示词](AGENT_HANDOFF.md) · [研发全景](../../../../docs/diagram/煤球_AI研发文件全景.md)
