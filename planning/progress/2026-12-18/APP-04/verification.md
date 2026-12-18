# APP-04 验证记录 · 双端与后端质量门禁

- **日期**：2026-12-18
- **分支 / Worktree**：`feat/APP-04-quality-gates`（`F:\chongwu\wt-app-04`）
- **交付范围**：
  - [policy.json](../../../../e2e/gates/policy.json)：正式包隔离、未批能力 `fail-closed` 与跨层引用策略；
  - [check_architecture_and_isolation.py](../../../../e2e/gates/check_architecture_and_isolation.py)：5 组可执行架构/隔离/安全/OpenAPI 门禁脚本（支持 `--root` 独立验证）；
  - [test_gates.py](../../../../e2e/gates/test_gates.py)：1 项实仓正向验证 + 5 项临时目录独立负例测试；
  - [.github/workflows/ci.yml](../../../../.github/workflows/ci.yml)：保留 `changes` 与 `governance-check`，新增 `architecture-and-isolation-gates`、`backend`（MySQL 8.4）、`frontend-android`、`frontend-ios-unsigned`（`macos-latest`）与 `ci-summary`。

## 1. 本地实测命令与结果

```powershell
# 在 F:\chongwu\wt-app-04 执行
python -B -X utf8 e2e/gates/check_architecture_and_isolation.py
python -B -X utf8 -m unittest discover -s e2e/gates -v
git diff --check
git grep -nE '^(<{7}|={7}|>{7})' -- ':!.github/workflows/ci.yml'
```

- **实仓门禁扫描**：`GATE OK: 5/5 checks passed for F:\chongwu\wt-app-04`（退出码 `0`）；
- **正/负例单元测试（`unittest`）**：**`Ran 6 tests in 1.338s — OK`**（退出码 `0`）：
  1. `test_real_repository_passes_all_gates`：实仓通过 5/5 检查；
  2. `test_negative_cross_layer_reference_fails`：命中 `[ARCH-CROSS-LAYER]` 越层引用并返回非零；
  3. `test_negative_demo_and_fast_forward_markers_fail`：命中 `[REL-ISOLATION-DEMO]`（`clockOffset`/`fastForward`/`fake_identity`）并返回非零；
  4. `test_negative_unapproved_ble_or_health_permission_fails`：命中 `[REL-FAIL-CLOSED-CAP]`（`BLUETOOTH_SCAN`/`flutter_blue`）并返回非零；
  5. `test_negative_backend_async_blocking_and_hardcoded_dsn_fail`：命中 `[BE-SYNC-AND-SECRET]`（`async def readyz` 调同步 DB 及明文 DSN）并返回非零；
  6. `test_negative_broken_openapi_ref_fails`：命中 `[CONTRACT-OPENAPI]` 悬空 `$ref` 并返回非零；
- **Workflow YAML 校验**：`ci.yml OK: 7 jobs -> changes, governance-check, architecture-and-isolation-gates, backend, frontend-android, frontend-ios-unsigned, ci-summary`（`on.pull_request` 与 `on.push` 均覆盖 `[develop, main]`，`frontend-ios-unsigned` 指定 `macos-latest` 与 `flutter build ios --no-codesign`）；
- `git diff --check` 退出码 `0`，合并冲突标记搜索退出码 `1`（无匹配）。

## 2. 未在本地执行的项（Anti-Fake 声明）

- **远端 GitHub Actions（含 `ubuntu-latest` 全量与 `macos-latest` iOS 无签名编译）**：本地分支合并前尚未触发远端 Runner，已在合入 PR `#1` 时按双路径实跑补齐（见第 3 节）；
- **真机与外部系统项**：BLE 心率真机（`APP-05`/`06`）、锁屏三档音频（`Q01`/`APP-08`）、真实微信/Apple 登录（`GI`）与生产迁移均不在本 CI 覆盖范围内，在 `ci-summary` 中显式列为未执行项。

## 3. 远端 GitHub Actions 首次实跑记录（PR 与 push 双路径）

- **PR `#1` 全量实跑（Run `#50303460139` · `pull_request` · 提交 `96654f7`）**：[运行记录](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/50303460139) 全部 **7/7** 作业通过：`changes`（`9s`）、`governance-check`（`9s`）、`architecture-and-isolation-gates`（`9s`）、`backend`（`38s`，`MySQL 8.4` 容器）、`frontend-android`（`3m42s`）、`frontend-ios-unsigned`（`3m37s`，`macos-latest`）、`ci-summary`（`3s`）；
- **`develop` `push` 全量实跑（Run `#50306303758` · `push` · 提交 `0e973b9`）**：[运行记录](https://github.com/nieshengkang/mochi-fit-sleep/actions/runs/50306303758) `changes` 按预期 `skipped`（`0s`），全部 **6/6** 活跃作业 `success`：`governance-check`（`9s`）、`architecture-and-isolation-gates`（`13s`）、`backend`（`40s`）、`frontend-android`（`5m12s`）、`frontend-ios-unsigned`（`3m37s`，`macos-latest`）、`ci-summary`（`3s`）；
- **仍未执行边界（Anti-Fake 不变）**：BLE 心率/消耗真机（`GH` / `APP-05` / `APP-06`）、15/30/60 分钟锁屏音频中断（`Q01` / `APP-08`）、真实微信/密码/Apple 登录及注销 SLA（`GI` / `Q02`）与生产库压测仍未执行。
