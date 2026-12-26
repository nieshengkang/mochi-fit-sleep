# Blocked Queue（阻断队列）

| 任务 / 专题 | 阻断原因 | 负责解阻方（AI / 人工 CTO / 外部） | 关联 CCR 或 Decision | 登记日期 |
|---|---|---|---|---|
| APP-05 / 06 · GH | [双端离线回放与六组预审](progress/2026-12-26/APP-15/README.md)已随 PR #21 合入。[PR #23](progress/2026-12-26/PR-23/README.md) 将 Swift 和 Java 合成回放纳入 CI。真机 0/6，仍缺设备与固件范围、知情同意、阈值及 GH 签核。真实采集保持关闭 | 产品 / 隐私负责人 / QA | [六组设备验证单](progress/2026-12-18/p1-app/device-matrix.csv) | 2026-12-18 |

已解阻记录：
- 2026-12-18 人工 CTO 批准 `APP-01～03 · G0` 产品边界，详见 [10-双端App与手环边界人工裁决补充-v1.0.md](../docs/01-prd/10-双端App与手环边界人工裁决补充-v1.0.md)。
- 2026-12-18 人工 CTO 确认 `GD` 协作模式保持 `FULL`。
- 2026-12-18 人工 CTO 批准 `GW` 首组三项（`APP-01～03`）开工授权，并同意 `APP-01` 的 iOS 首轮采用 GitHub Actions `macos-latest` 无签名编译门禁。
- 2026-12-18 人工 CTO 批准将 `APP-01` 合入 `develop` 并启动 `APP-04`。
- 2026-12-18 人工 CTO 批准将 `APP-04` 合入本地 `develop`（合入提交 `98fbe82`，架构门禁 `5/5` 与单测 `6/6` 已在 `develop` 复测通过）。
- 2026-12-18 人工 CTO 批准合入 PR `#1` 至远端 `origin/develop`（合入提交 `0e973b9`），PR CI（`#50303460139`）与 `develop` `push` CI（`#50306303758`）均全量通过（含 `macos-latest` `flutter build ios --no-codesign`），`APP-01` 正式转为 `DONE`。
- 2026-12-18 人工 CTO 批准启动 `APP-07`（游客首页与运动计时）：已在独立 Worktree `F:\chongwu\wt-app-07`（分支 `feat/APP-07-guest-home-workout-timer` @ `c6c86ee`）完成实现与容器构建/17 项全量自动化测试及门禁校验，待审 `REVIEW`。
- 2026-12-19 人工 CTO 批准合入 PR `#2` 至远端 `origin/develop`（合入提交 `2ec6c7e`），PR CI（`#50466614023`）与 `develop` `push` CI（`#50482565084`）双路径全绿（含 `macos-latest` `flutter build ios --no-codesign`）；`APP-07` 正式归档为 `DONE`（物理真机小屏大字与读屏验收留待后续真机阶段）。
- 2026-12-19 Wave 2 无外部阻断任务 `APP-08`（并发音频与锁屏验证，依赖 `APP-04` + `APP-07`）晋升至主台账 `READY`（待人工 CTO 拍板 4 项实施决策后开工编码；`Q01` 真机锁屏验证仍保持 `OPEN`）。
- 2026-12-19 PR `#3`（`APP-07 -> DONE` 台账归档与 `APP-08` 晋升）已合入 `origin/develop`（`acbaa5b`），`develop` `push` CI（`#50491678420`）`success`。
- 2026-12-20 人工 CTO 批准 `APP-08` 四项实施决策（原生 `AVFoundation` + Android `AudioTrack` 桥接、非商用合成测试短音源、后台音频最小权限与 `fail-closed` 口径、`C09/C10` 原生 App 映射）并批准合入 PR `#4` 至 `origin/develop`（`2527c7f`）；PR `#4` CI（`#50498199828`）与 `develop` `push` CI（`#50587285124`）均全绿，`APP-08` 更新为 `REVIEW`（待物理真机完成 `Q01` / `C09` / `C10` 后再转 `DONE`）。
- 2026-12-20 人工 CTO 批准 `GI + GC` 登录契约扩展 `D1`～`D8`（[CCR-20261220-APP-09](ccr/CCR-20261220-APP-09-auth-login-contract.md)）并批准合入 PR `#7`（`APP-09` 登录与授权服务）至 `origin/develop`（`9a3bb2f`）；PR `#7` CI（`#50597938705`）与 `develop` `push` 全量 CI（`#50599516538`）双路径全绿，`APP-09` 正式归档为 `DONE`（微信/Apple/SMTP 真实外部开关继续保持 `fail-closed`），下游无外部阻断任务 `APP-11`（活动保存与衣橱权益）晋升为主台账 `READY`。
- 2026-12-20 人工 CTO 拍板 `APP-11` 5 项契约细则（`rain_purr_v1` 曲目白名单、运动类型-计划秒数绑定与 `422`/5 分钟未来偏差、`a03_result_exception` 会话单条配额、墓碑优先于幂等重放、`weekly`/`history` 严守 `openapi.yaml`）并批准合入 PR `#9` 至 `origin/develop`（`0c2f3c5`）；PR `#9` CI（`#50639372187`）与 `develop` `push` 全量 CI（`#50639812677`）双路径全绿，`APP-11` 正式归档为 `DONE`，下游无外部阻断任务 `APP-13`（晨记和回顾服务）晋升为主台账 `READY`。
- 2026-12-21 人工 CTO 拍板 `APP-13` 5 项契约细则（`clearTimes` 清空与省略保留、起床未来偏差 `5 分钟` 与近 7 天写入/`DELETE`+历史不限、`move` 约束与错误顺序、删除幂等与同日重建、`journals` 独立游标分页）并批准合入 PR `#11` 至 `origin/develop`（`072363d`）；PR `#11` CI（`#50706151232`）与 `develop` `push` 全量 CI（`#50706464660`）双路径全绿，`APP-13` 正式归档为 `DONE`（后端核心服务全部收口，`8/16` 完成 50%）；下游 `APP-10`（依赖 `APP-07 + APP-08 + APP-09`）暂未晋升，待 `APP-08` 物理真机 `Q01/C09/C10` 闭环或人工明确批准并行开工。
- 2026-12-24 人工批准 `APP-10` 并行开工与晋升，并批准将 PR `#13`（`APP-10` 客户端账号与隐私）合入 `origin/develop`（`8266f6d`）；PR `#13` CI（`#51542726823` attempt 2）与 `develop` `push` 全量 CI（`#51547493987`）双路径全绿，`APP-10` 正式归档为 `DONE`（`9/16` 完成 56.25%），下游 `APP-12`（记录同步与结果展示）晋升至主台账 `READY`；`APP-08` 仍保持 `REVIEW`（待物理真机 `Q01/C09/C10`），真实微信/Apple/SMTP 凭据、`Q02` 法务定稿与 `GH` 手环能力继续保持 `fail-closed`。
- 2026-12-24 人工批准 `APP-12` `D1`～`D5` 方案，完成开发并通过本地 `flutter test` `46/46`、Debug APK `153M` 及门禁；PR `#15` 合入 `origin/develop`（`74540ca`），PR CI（`#51557560259`）与 `develop` `push` 全量 CI（`#51573538675`）双路径全绿，`APP-12` 正式归档为 `DONE`（`10/16` 完成 62.5%），下游 `APP-14`（晨记编辑与七日趋势）晋升至主台账 `READY`；`APP-08` 仍保持 `REVIEW`，真实外部凭据与 `GH` 继续保持 `fail-closed`。
- 2026-12-24 人工批准 `APP-14` `D1`～`D5` 方案，完成开发并通过本地 `flutter analyze`（0 issues）、`flutter test` `54/54`、Debug APK `153M` 及门禁；PR `#17` 合入 `origin/develop`（`0bb9272`），PR CI（`#51583476362` attempt 2）与 `develop` `push` 全量 CI（`#51586886965` attempt 3，含 `MySQL 8.4`、Android APK 与 `macos-latest` iOS 无签名编译）双路径全绿，`APP-14` 正式归档为 `DONE`（`11/16` 完成 68.8%），下游 `APP-16`（基础闭环集成验收）晋升至主台账 `READY`；`APP-08` 仍保持 `REVIEW`，真实外部凭据、`Q02` 法务定稿与 `GH`（含 `APP-15`）继续保持 `fail-closed`。
- 2026-12-24 `APP-16`（基础闭环集成验收）自动化阶段通过 PR `#19` 合入 `origin/develop`（`ed4b37f`，PR CI `#51596643673` `success`）：契约与发布扫描 `5/5`、隔离 `MySQL 8.4.9` 迁移升降级回退 + 真实 FastAPI 双账号 HTTP E2E `11/11`、后端全量 `pytest` `38 passed`；因物理真机项（`Q01/C09/C10`、蓝牙关闭真机回归、Keychain/KeyStore、读屏、Release 签名包）与外部审批项（真实微信/Apple/SMTP、`Q02` 法务定稿、`Q05` 埋点、`Q06` 兼容下限）仍未执行，`APP-16` 诚实归档为 **`REVIEW`**（禁止据此直接发布）。
