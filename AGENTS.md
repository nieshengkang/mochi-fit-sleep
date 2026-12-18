# AGENTS.md — 煤球运动睡眠助手（mochi-fit-sleep）

所有 AI Agent / Worker 开始任何任务前必须先读取本文件。

## 1. 资料权威优先级

```text
SSOT（docs/00-ssot/01-SSOT-煤球运动睡眠助手-v1.0.md）
  > PRD 与已批准的人工裁决补充（docs/01-prd/）
    > 技术基线（docs/02-architecture/01-TECH-BASELINE-煤球运动睡眠助手-v1.0.md）
      > 数据库 Schema（docs/03-database/）
        > API / OpenAPI / Event 契约（docs/04-api/）
          > 测试矩阵与验收标准（docs/07-testing/）
            > 工程协作规范（docs/08-engineering/）
```

## 2. 通用红线（严禁违反）

- 不得自行修改已封板的产品规则或扩大 V1 范围；
- 发现规则缺失或冲突时，列为 `BLOCKER` 或提交 `CCR` 等待人工裁决，不得临场猜测；
- 不得擅自扩大当前任务/Issue Scope，不得顺手重构无关模块；
- 不得修改当前任务 `Forbidden Modules` 或未经授权的保护基线文件（含 `assets/`、`产品形象ip/`、`图标精修版/`）；
- 不得直接 `push` 到 `main` 或 `develop`；
- 不得在测试未通过时声称完成，不得把浏览器原型/Mock/Fixture 通过冒充真实联调或微信真机验收通过；
- 新增高风险或未完成全链验证的能力，默认开关应保持 `fail-closed`（默认关闭，需显式启用）。

## 3. 技术基线（已确认主栈，工程版本与门禁待建仓补全）

- **原型与资产构建**：`python prototype/build.py`（仅用于打包 `prototype/` 交互原型至 `图标精修版/煤球运动睡眠助手.html`）
- **后端技术栈**：`Python / FastAPI`（`D00` 2026-12-18 已确认主栈，治理档位 `GD` 已确认 `FULL`；具体版本与部署容量待隔离环境验证）
- **前端/客户端技术栈**：`Flutter`（iOS + Android 双端 App；`D00` 与 `G0` 2026-12-18 已确认，原微信小程序仅按需保留极简登录确认页；具体版本与系统下限待 `Q06` 实测）
- **数据存储**：`MySQL`（`D00` 2026-12-18 已确认主栈，推荐 `MySQL 8.4 LTS / InnoDB` 待隔离验证）
- **模块边界约束**：
  - 服务端必须从有效登录会话提取 `accountId`，禁止信任客户端传入的账号字段；
  - 所有写接口（运动/助眠/晨记/穿戴/授权）须带唯一操作号 `requestId` 实现幂等，写入前核验 `saveEnabled` 与授权/记录版本，禁止跨账号读写或客户端直接覆盖；
  - 正式 App / 小程序发布包严禁包含原型演示工具（时段切换、一周示例、快进、样例身份、本地模拟同步）。
- **架构与质量检查命令**：
  - 后端测试命令：`cd backend && uv sync --frozen && uv run pytest -v`（已接入 `.github/workflows/ci.yml` `backend` 作业，并在本地独立 `MySQL 8.4` 完成实测）
  - 前端构建与检查命令：`cd frontend && flutter pub get && flutter analyze && flutter test && flutter build apk --debug`（Android 已通过方案 A Docker 容器及 CI `ubuntu-latest` 实测；iOS 无签名编译 `flutter build ios --no-codesign` 已通过 `.github/workflows/ci.yml` `macos-latest` 在 PR `#1` 与 `develop` `push` 双路径实跑通过）
  - 架构检查命令：`python -B -X utf8 e2e/gates/check_architecture_and_isolation.py` 与门禁正负例单测 `python -B -X utf8 -m unittest discover -s e2e/gates -v`（已接入 `.github/workflows/ci.yml` `architecture-and-isolation-gates` 作业）

## 4. 产品硬规则（提炼自 SSOT / PRD V1.0）

- 统一使用北京时间 `Asia/Shanghai`（左闭右开区间），自然周周一 `00:00` 起算；活动按开始日归属，总时长先按秒相加再向下取整为分钟；
- 有效运动与助眠门槛为单次累计实际秒数 `≥ 300` 秒（不拼接短记录、暂停/缓冲/中断不计入）；
- 夜间回顾窗口为 `[D-1 18:00, D 04:00)`，仅引用**服务端已确认**的 `stretch` 与有效助眠播放，排除待同步/未达标/已删除及其他运动；
- 首次打开直接进入 `02 今日`，不得强制全屏登录；账号登录、记录保存授权（新账号默认关）、穿戴保存各自独立校验；
- 助眠结束静默处理（不自动重播、不弹登录/获奖/强制晨记弹窗）；运动与听音可并行且独立计时；
- 晨记按 `account + wakeDay` 唯一，仅支持含今天在内的近 7 个自然日；无时间时不展示 0 小时、不按 0 参与均值；
- 六件装扮仅支持单选试穿（不能叠穿）；仅「冠军星光奖杯」在首条满 300 秒且确认保存后授奖一次；主题偏好仅存设备本地；
- **V1 明确不做**：动作识别、步数/微信运动/手表联动、心率/热量/配速/课程/排名、多轨混音、自动睡眠监测、就寝提醒、睡眠分/活力分/深睡分期/医学诊断、强制手机号或微信头像昵称、积分/商店/付费/社交。

## 5. Definition of Done（完成定义）

任一开发任务仅在同时满足以下条件时才可声明完成：
- Acceptance Criteria 逐条满足；
- 对应单元测试、集成测试与架构检查全部通过（给出精确命令与结果，不模糊表述）；
- 无未披露的 Contract / Schema / Event / 配置开关变更；
- PR 描述完整（范围、影响面、测试证据、回滚方案、遗留风险）；
- 若涉及 UI 或跨端主链，真实运行证据已归档至 `planning/progress/<YYYY-MM-DD>/<topic>/`。

## 6. 已批准的增量裁决索引

> 后续如有人工产品裁决，按时间顺序在此追加一行摘要与文档链接，不覆盖历史原稿。

- **2026-12-18（G0 / CCR-20261218-APP-01）**：正式业务主体转为 iOS + Android 双端 App（小程序仅按需保留极简登录确认页）；支持微信快捷登录、账号密码登录与 iOS 并列 Apple 登录，严禁按昵称合并；放开标准 BLE 实时心率验证与实测分级活动消耗（严禁估算），无手环计时、300 秒门槛与四层独立授权不变；明确 `PRD A03` 结果页单条主动保存例外及 `PRD §09` 装扮保存独立校验。详见 [10-双端App与手环边界人工裁决补充-v1.0.md](docs/01-prd/10-双端App与手环边界人工裁决补充-v1.0.md)。
