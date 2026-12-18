# Blocked Queue（阻断队列）

| 任务 / 专题 | 阻断原因 | 负责解阻方（AI / 人工 CTO / 外部） | 关联 CCR 或 Decision | 登记日期 |
|---|---|---|---|---|
| APP-01 · 构建验收 | 已合入本地 develop；Android 已通过 Docker 容器实测构建与单测；仅剩 iOS 无签名编译（flutter build ios --no-codesign）待 APP-04 合入并触发 GitHub Actions macos-latest 实跑 | Frontend / QA | [Q06](OPEN_DECISIONS.md) | 2026-12-18 |
| APP-07 · 游客计时 | APP-01 双端骨架已合入本地 develop，仅待人工批准启动 APP-07 | Frontend | [第一批依赖](ISSUE_CATALOG.csv) | 2026-12-18 |
| APP-05 / 06 · GH | 等待客户端工程、测试设备与授权、型号及实时阈值。禁止提前开启真实采集 | 产品 / 隐私负责人 / QA | [六组设备验证单](progress/2026-12-18/p1-app/device-matrix.csv) | 2026-12-18 |

已解阻记录：
- 2026-12-18 人工 CTO 批准 `APP-01～03 · G0` 产品边界，详见 [10-双端App与手环边界人工裁决补充-v1.0.md](../docs/01-prd/10-双端App与手环边界人工裁决补充-v1.0.md)。
- 2026-12-18 人工 CTO 确认 `GD` 协作模式保持 `FULL`。
- 2026-12-18 人工 CTO 批准 `GW` 首组三项（`APP-01～03`）开工授权，并同意 `APP-01` 的 iOS 首轮采用 GitHub Actions `macos-latest` 无签名编译门禁。
- 2026-12-18 人工 CTO 批准将 `APP-01` 合入 `develop` 并启动 `APP-04`（当前 `APP-04` 已完成本地正/负例与工作流构建，待审 `REVIEW`）。
