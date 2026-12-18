# 煤球运动睡眠助手 · AI 协作与研发进度

2026-12-18 本地快照，包含尚未提交的 W1 排期。双击同目录 HTML 即可查看，点选节点查看依据，支持搜任务、放大与导出。PNG 可直接分享。

W1 正在排期，7 项受阻，0 项可开工。需确认 App 范围、协作模式以及首组三项启动授权。后续任务、合并与发布分别审批。图中为角色分工和计划依赖，未表示已启动执行线程。当天的状态以生成时的本地文件为准。

流程箭头依据执行协议和团队协作规范，任务箭头依据主台账 dependencies 列。仅展示研发治理，不涉及数据库结构、生产连接或临床数据。

## 节点与来源

### 第一批进度

当前为本地排期快照。7 项全部受阻，尚未启动研发。后续 9 项只在候选表中。

- [WORK_STATE.md · 10](../../WORK_STATE.md#L10)  - CURRENT_STATUS: BLOCKED（产品边界与首组启动待确认，当前 READY 为 0）
- [WORK_STATE.md · 19](../../WORK_STATE.md#L19)  - 主台账已登记第一批 7 项，任务卡列明目录、验收和测试。16 项候选中其余 9 项暂不启动。
- [WORK_STATE.md · 11](../../WORK_STATE.md#L11)  - VERIFIED_BASELINE: 837d6d0 已在远程设计分支，复核时 main、develop 均为 257d60b，未合入 App 变更。

### 基线复核

已检查项目规则和交付依据，发现的冲突进入待裁决清单。

- [WORK_EXECUTION_PROTOCOL.md · 16](../../WORK_EXECUTION_PROTOCOL.md#L16)  W0 BOOTSTRAP_VALIDATION（基线校验，不写业务代码）
- [planning/progress/2026-12-18/wave1/README.md · 39](../../planning/progress/2026-12-18/wave1/README.md#L39)  离线检查 5/5 通过，16 项候选依赖无环，原 PRD 49 个用例编号均有映射。两项差异检查退出码 0，合并标记搜索退出码 1（无匹配）。另逐项核对了 CI 要求的四个治理文件。未据此认定业务测试、真实授权、设备联调或正式构建通过。

### 排期评审

你在这里。主控已经列出第一批 7 项，当前待确认产品边界、协作模式和首组开工范围。

- [WORK_EXECUTION_PROTOCOL.md · 17](../../WORK_EXECUTION_PROTOCOL.md#L17)  → W1 EXECUTION_READY（输出近期可并行队列，等人工批准）
- [WORK_STATE.md · 9](../../WORK_STATE.md#L9)  - CURRENT_PHASE: W1_EXECUTION_READY（排期评审）
- [WORK_STATE.md · 10](../../WORK_STATE.md#L10)  - CURRENT_STATUS: BLOCKED（产品边界与首组启动待确认，当前 READY 为 0）

### 分工开发

获批后按任务隔离分支，执行开发和测试。

- [WORK_EXECUTION_PROTOCOL.md · 18](../../WORK_EXECUTION_PROTOCOL.md#L18)  → W2 WAVE_IN_PROGRESS（并发执行任务/专题切片，跟踪 PR/CI/CCR/Blocker）

### 集成复核

依据合入 develop 的代码和流水线结果核对跨模块行为，并更新台账。

- [WORK_EXECUTION_PROTOCOL.md · 19](../../WORK_EXECUTION_PROTOCOL.md#L19)  → W3 INTEGRATION_REVIEW（合并后做跨模块一致性与核心链路复核）

### 下批规划

继续滚动规划未来一至两周，回到 W1 评审。

- [WORK_EXECUTION_PROTOCOL.md · 20](../../WORK_EXECUTION_PROTOCOL.md#L20)  → W4 NEXT_WAVE_PLANNING（只滚动细化下 1~2 周，不一次写死全项目）

### 发布审批

通过发布候选验收后，由你单独批准发布到 main。

- [WORK_EXECUTION_PROTOCOL.md · 23](../../WORK_EXECUTION_PROTOCOL.md#L23)  → RELEASE（人工独立批准合并 main）

### 你 · CTO

产品裁决、开工、合并、发布分别授权。

- [WORK_EXECUTION_PROTOCOL.md · 3](../../WORK_EXECUTION_PROTOCOL.md#L3)  本协议定义主控 AI（Work / Orchestrator）、执行 AI（Workers）与人类决策者（CTO）之间的协作状态机与门禁规则。
- [WORK_EXECUTION_PROTOCOL.md · 43](../../WORK_EXECUTION_PROTOCOL.md#L43)  4. 启动新一波开发（批准规划 ≠ 批准开发）；

### 主控 AI

主控维护状态与台账，依照产品基线判断准入，协调文件所有权。

- [WORK_EXECUTION_PROTOCOL.md · 3](../../WORK_EXECUTION_PROTOCOL.md#L3)  本协议定义主控 AI（Work / Orchestrator）、执行 AI（Workers）与人类决策者（CTO）之间的协作状态机与门禁规则。
- [.ai/OWNERSHIP.md · 9](../../.ai/OWNERSHIP.md#L9)  WORK_STATE.md、planning/ 任务台账  ·  主控 AI（Work / Orchestrator）；执行 Worker 只提交任务报告或进度证据，由主控统一更新台账
- [planning/AI_TEAM_OPERATING_MODEL.md · 29](../../planning/AI_TEAM_OPERATING_MODEL.md#L29)  → 计算 READY 队列并检查共享文件冲突

### 前端 AI

Flutter 双端工程。该岗位在获得授权后按任务范围执行，当前未运行。

- [.ai/OWNERSHIP.md · 13](../../.ai/OWNERSHIP.md#L13)  frontend/（或小程序正式目录，待 D00 确定）根配置、锁文件、共享基础层  ·  Frontend 主岗位唯一编辑（多端共享同一工程时，其余端不得并发修改公共配置）
- [WORK_EXECUTION_PROTOCOL.md · 3](../../WORK_EXECUTION_PROTOCOL.md#L3)  本协议定义主控 AI（Work / Orchestrator）、执行 AI（Workers）与人类决策者（CTO）之间的协作状态机与门禁规则。
- [planning/AI_TEAM_OPERATING_MODEL.md · 31](../../planning/AI_TEAM_OPERATING_MODEL.md#L31)  → 创建隔离 Worktree（或原生多 Agent 隔离工作区）

### 后端 AI

服务与契约草案。该岗位在获得授权后按任务范围执行，当前未运行。

- [.ai/OWNERSHIP.md · 12](../../.ai/OWNERSHIP.md#L12)  backend/（正式目录待 D00 确定）  ·  Backend 岗位
- [WORK_EXECUTION_PROTOCOL.md · 3](../../WORK_EXECUTION_PROTOCOL.md#L3)  本协议定义主控 AI（Work / Orchestrator）、执行 AI（Workers）与人类决策者（CTO）之间的协作状态机与门禁规则。
- [planning/AI_TEAM_OPERATING_MODEL.md · 31](../../planning/AI_TEAM_OPERATING_MODEL.md#L31)  → 创建隔离 Worktree（或原生多 Agent 隔离工作区）

### 测试 AI

自动检查与验收。该岗位在获得授权后按任务范围执行，当前未运行。

- [.ai/OWNERSHIP.md · 14](../../.ai/OWNERSHIP.md#L14)  e2e/、集成测试、架构门禁脚本、.github/workflows/  ·  QA / 工程治理岗位（变更门禁规则需在 PR 中显式说明）
- [WORK_EXECUTION_PROTOCOL.md · 3](../../WORK_EXECUTION_PROTOCOL.md#L3)  本协议定义主控 AI（Work / Orchestrator）、执行 AI（Workers）与人类决策者（CTO）之间的协作状态机与门禁规则。
- [planning/AI_TEAM_OPERATING_MODEL.md · 31](../../planning/AI_TEAM_OPERATING_MODEL.md#L31)  → 创建隔离 Worktree（或原生多 Agent 隔离工作区）

### 独立 AI 审查

按协议由独立审查者检查变更。当前 CI 只启用治理检查，正式构建与业务门禁尚待建设。

- [planning/AI_TEAM_OPERATING_MODEL.md · 34](../../planning/AI_TEAM_OPERATING_MODEL.md#L34)  → 独立 AI Reviewer 只读审查
- [planning/AI_TEAM_OPERATING_MODEL.md · 33](../../planning/AI_TEAM_OPERATING_MODEL.md#L33)  → 提交 PR + 触发分层 CI
- [planning/progress/2026-12-18/wave1/README.md · 25](../../planning/progress/2026-12-18/wave1/README.md#L25)  3. 契约和测试。数据库、API、测试、发布目录目前只有说明文件。CI 仅启用文件存在与合并标记检查。设计分支 push 不触发 develop/main 专用检查。未发现本次提交对应的 push 运行记录。

### 你 · CTO

主控跟进合并后的全量检查与回归，发布仍需单独批准。

- [planning/AI_TEAM_OPERATING_MODEL.md · 35](../../planning/AI_TEAM_OPERATING_MODEL.md#L35)  → 人类 CTO 批准 Merge 到 develop
- [planning/AI_TEAM_OPERATING_MODEL.md · 36](../../planning/AI_TEAM_OPERATING_MODEL.md#L36)  → 全量 CI 验收 + QA 回归
- [WORK_EXECUTION_PROTOCOL.md · 45](../../WORK_EXECUTION_PROTOCOL.md#L45)  6. 开启默认关闭的生产开关或发布到 main。

### 当前阻断

确认 App 与小程序的职责边界、协作模式以及首组三项的开工授权。手环测试有独立授权条件。

- [planning/BLOCKED_QUEUE.md · 5](../../planning/BLOCKED_QUEUE.md#L5)  APP-01～03 · G0  ·  双端 App 与原小程序的产品边界待裁决，原 SSOT 尚未纳入手环及健康指标  ·  人工 CTO  ·  APP 变更  ·  2026-12-18
- [planning/BLOCKED_QUEUE.md · 6](../../planning/BLOCKED_QUEUE.md#L6)  APP-01～03 · GD / GW  ·  技术栈已选，待确认协作模式和首组三项开工范围  ·  人工 CTO  ·  D00 · 首批排期  ·  2026-12-18
- [WORK_STATE.md · 12](../../WORK_STATE.md#L12)  - CURRENT_AUTHORIZATION: 技术路线已确认，允许首批研发准备。无业务开发、共享契约生效、合并或生产部署授权。

### APP-01  Flutter 双端空工程

待补 Flutter、Android 与 iOS 构建环境。当前状态为受阻。

- [planning/ISSUE_CATALOG.csv · 2](../../planning/ISSUE_CATALOG.csv#L2)  APP-01,双端最小工程,frontend,1,P1,BLOCKED,G0 GD GW,D00 Q06,,progress/2026-12-18/p1-app/issues.md#app-01
- [planning/progress/2026-12-18/p1-app/issues.md · 12](../../planning/progress/2026-12-18/p1-app/issues.md#L12)  ### APP-01 双端最小工程
- [planning/progress/2026-12-18/wave1/README.md · 9](../../planning/progress/2026-12-18/wave1/README.md#L9)  APP-01  ·  Frontend 独占 frontend/ 工程入口与依赖锁。仅建双端空工程  ·  分析和启动测试、Android 构建、macOS 上的 iOS 构建、依赖与正式包隔离检查。任一端未测单列
- [planning/BLOCKED_QUEUE.md · 7](../../planning/BLOCKED_QUEUE.md#L7)  APP-01 · 构建验收  ·  Windows 未检出 Flutter 及完整 Android 构建环境，iOS 需 macOS / Xcode 构建证据  ·  Frontend / QA  ·  Q06  ·  2026-12-18

### APP-02  服务端隔离工程

Python · FastAPI · MySQL。当前状态为受阻。

- [planning/ISSUE_CATALOG.csv · 3](../../planning/ISSUE_CATALOG.csv#L3)  APP-02,服务端最小工程,backend,1,P1,BLOCKED,G0 GD GW,D00 Q03,,progress/2026-12-18/p1-app/issues.md#app-02
- [planning/progress/2026-12-18/p1-app/issues.md · 22](../../planning/progress/2026-12-18/p1-app/issues.md#L22)  ### APP-02 服务端最小工程
- [planning/progress/2026-12-18/wave1/README.md · 10](../../planning/progress/2026-12-18/wave1/README.md#L10)  APP-02  ·  Backend 仅修改 backend/ 基础配置、连接层、测试。无业务表、接口或线上连接  ·  隔离 MySQL 8.4 启停、连接释放、错误配置拒绝、权限与日志脱敏测试，记录连接池预算

### APP-03  会话与记录契约草案

提交评审，批准后才能生效。当前状态为受阻。

- [planning/ISSUE_CATALOG.csv · 4](../../planning/ISSUE_CATALOG.csv#L4)  APP-03,会话与记录契约评审,backend,1,P1,BLOCKED,G0 GD GW,PRD10-11 Q02 Q03 Q04,,progress/2026-12-18/p1-app/issues.md#app-03
- [planning/progress/2026-12-18/p1-app/issues.md · 32](../../planning/progress/2026-12-18/p1-app/issues.md#L32)  ### APP-03 会话与记录契约评审
- [planning/progress/2026-12-18/wave1/README.md · 11](../../planning/progress/2026-12-18/wave1/README.md#L11)  APP-03  ·  Backend 在 planning/ccr/ 独立文件提出契约草案，不写正式契约  ·  核对 PRD §10–11，列出重试、换号、撤回、删除、移日与唯一授奖的时序及期望结果。提交评审，未批不实施

### APP-04  双端与后端质量门禁

依赖 01 + 02  ·  测试 AI。当前状态为受阻。

- [planning/ISSUE_CATALOG.csv · 5](../../planning/ISSUE_CATALOG.csv#L5)  APP-04,双端与后端质量门禁,qa,1,P1,BLOCKED,APP-01 APP-02,D00 E08 E11,,progress/2026-12-18/p1-app/issues.md#app-04
- [planning/progress/2026-12-18/p1-app/issues.md · 42](../../planning/progress/2026-12-18/p1-app/issues.md#L42)  ### APP-04 双端与后端质量门禁
- [planning/progress/2026-12-18/wave1/README.md · 17](../../planning/progress/2026-12-18/wave1/README.md#L17)  - APP-01 和 APP-02 均交接后，由 QA 接手 APP-04 的 CI 配置。原有治理检查保留，构建和测试命令以实际跑通的结果为准。

### APP-05  iOS 心率通道验证

依赖 01 + 设备及授权。当前状态为受阻。

- [planning/ISSUE_CATALOG.csv · 6](../../planning/ISSUE_CATALOG.csv#L6)  APP-05,iOS 心率通道验证,frontend,1,P1,BLOCKED,APP-01 GH,CCR-20261218-APP-01 Q06,,progress/2026-12-18/p1-app/issues.md#app-05
- [planning/progress/2026-12-18/p1-app/issues.md · 52](../../planning/progress/2026-12-18/p1-app/issues.md#L52)  ### APP-05 iOS 心率通道验证
- [planning/BLOCKED_QUEUE.md · 9](../../planning/BLOCKED_QUEUE.md#L9)  APP-05 / 06 · GH  ·  等待客户端工程、测试设备与授权、型号及实时阈值。禁止提前开启真实采集  ·  产品 / 隐私负责人 / QA  ·  六组设备验证单  ·  2026-12-18
- [planning/progress/2026-12-18/wave1/README.md · 19](../../planning/progress/2026-12-18/wave1/README.md#L19)  - APP-05 / 06 还需 GH 条件满足。蓝牙心率和活动消耗逐项判定，未验证保持关闭。后续任务不随首组三项自动开工。

### APP-06  Android 心率通道验证

依赖 01 + 设备及授权。当前状态为受阻。

- [planning/ISSUE_CATALOG.csv · 7](../../planning/ISSUE_CATALOG.csv#L7)  APP-06,Android 心率通道验证,frontend,1,P1,BLOCKED,APP-01 GH,CCR-20261218-APP-01 Q06,,progress/2026-12-18/p1-app/issues.md#app-06
- [planning/progress/2026-12-18/p1-app/issues.md · 62](../../planning/progress/2026-12-18/p1-app/issues.md#L62)  ### APP-06 Android 心率通道验证
- [planning/BLOCKED_QUEUE.md · 9](../../planning/BLOCKED_QUEUE.md#L9)  APP-05 / 06 · GH  ·  等待客户端工程、测试设备与授权、型号及实时阈值。禁止提前开启真实采集  ·  产品 / 隐私负责人 / QA  ·  六组设备验证单  ·  2026-12-18
- [planning/progress/2026-12-18/wave1/README.md · 19](../../planning/progress/2026-12-18/wave1/README.md#L19)  - APP-05 / 06 还需 GH 条件满足。蓝牙心率和活动消耗逐项判定，未验证保持关闭。后续任务不随首组三项自动开工。

### APP-07  游客首页与运动计时

依赖 01  ·  无手环也可计时。当前状态为受阻。

- [planning/ISSUE_CATALOG.csv · 8](../../planning/ISSUE_CATALOG.csv#L8)  APP-07,游客首页与运动计时,frontend,1,P1,BLOCKED,APP-01,A01 A05 B01 B02 B03 B04 B07 B09 B10 E07 E09 E10,,progress/2026-12-18/p1-app/issues.md#app-07
- [planning/progress/2026-12-18/p1-app/issues.md · 72](../../planning/progress/2026-12-18/p1-app/issues.md#L72)  ### APP-07 游客首页与运动计时
- [planning/progress/2026-12-18/wave1/README.md · 18](../../planning/progress/2026-12-18/wave1/README.md#L18)  - APP-01 交接后可单独评审 APP-07 游客计时。它不依赖手环、账号或云端可用性。

## 检查记录

无头 Edge 以离线文件方式打开，检查 22 个节点、来源、键盘搜索、放大复位、移动端弹窗以及 PNG 和 SVG 导出。无外网请求和脚本报错。参考文件改动后行号可能变化。
