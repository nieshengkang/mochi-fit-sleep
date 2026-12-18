# 技术基线 — 煤球运动睡眠助手（mochi-fit-sleep）

> 本文件描述当前已有原型与资产的技术基线，以及正式版开发的架构约束。正式版前后端技术栈与测试门禁命令**待人工拍板（见 [planning/OPEN_DECISIONS.md](../../planning/OPEN_DECISIONS.md) `D00`）**，未确定前严禁 AI 擅自选型落代码。

## 1. 当前基线与正式版选型状态

### 1.1 已有可运行原型与资产（已交付）
- **交互原型**：纯原生 HTML / CSS / JavaScript 单页架构（源码位于 `prototype/`），通过 `python prototype/build.py` 打包为可离线运行的单文件原型 `图标精修版/煤球运动睡眠助手.html`（内置 `localStorage` 体验存储、Web Audio 合成雨声与桌面演示控制台）。
- **设计系统与美术资产**：`assets/ip/`、`assets/scenes/`、`assets/motion/`、`assets/ui/`（WebP 透明层/场景图、MP4 静音循环头图与 `manifest.json` 索引），配套全套视觉总览 `图标精修版/UI视觉交付总览_图标精修版.png`。

### 1.2 正式版技术栈选型（已部分确认 · `D00` & `G0`）
- **端形态定位（`G0` 2026-12-18 已批准）**：正式业务主体转为 **iOS + Android 双端 App**；原微信小程序不再维护完整业务版，仅按需保留极简「快捷登录确认页」。详见 [10-双端App与手环边界人工裁决补充-v1.0.md](../01-prd/10-双端App与手环边界人工裁决补充-v1.0.md)。
- **双端 App 客户端（`D00` 已确认主栈）**：**Flutter + Dart**（具体稳定版本、系统集成细节及最低系统下限见 [architecture.md](../../planning/progress/2026-12-18/p1-app/architecture.md)，待 `APP-01` 与 `Q06` 实测锁定）。
- **后端服务（`D00` 已确认主栈）**：**Python + FastAPI**（推荐 Python 3.13 / Pydantic 2 / Uvicorn，待 `APP-02` 隔离验证）。
- **存储与中间件（`D00` 已确认主栈）**：**MySQL**（推荐 MySQL 8.4 LTS / InnoDB + SQLAlchemy 2 + PyMySQL + Alembic，待 `APP-02` 隔离验证；治理档位 `GD` 已确认 `FULL`，具体部署容量待隔离环境验证）。
- **音频与媒体能力**：`[待双端真机验证 Q01：三档预混音源（15/30/60 分钟末 15 秒渐弱）与 iOS/Android 后台/锁屏音频能力]`

## 2. 仓库与目录结构

```text
# 已有原型与设计资产（只读参考基线，未经批准不覆写）
assets/                 # 生产级 WebP / MP4 视觉资产及 manifest.json
prototype/              # 图标精修版交互原型源码（css/、js/、build.py）
产品形象ip/             # 原始透明 PNG、场景原图与未压缩动效
图标精修版/             # PRD（MD/HTML）、单文件交互原型、UI 视觉交付总览
.agents/                # IP-to-UI 设计工作流技能

# AI Coding 治理与正式工程骨架
.ai/                    # 角色定义（backend/frontend/qa）、文件所有权与模板
.github/                # CODEOWNERS、PR/Issue 模板与 CI 门禁配置
docs/                   # 权威分层文档（00-ssot ~ 09-deployment）
planning/               # 任务台账、CCR、阻塞队列、待裁决清单与验收证据
scripts/                # Git 分支初始化与 Worktree 管理脚本
backend/                # [待建] 正式版后端服务代码（Python + FastAPI）
frontend/               # [待建] 正式版双端 App 代码（Flutter：iOS + Android）
e2e/                    # [待建] 端到端与契约测试
```

## 3. 架构边界与明确禁止的写法

1. **会话与身份边界**：服务端必须从已校验的登录会话取得 `accountId`，**严禁信任请求体或参数中的账号字段**；所有读写接口按账号隔离校验，切换/退出/注销账号前必须清空旧视图与本地个人缓存并终止音频。
2. **写入幂等与版本并发**：运动 `workouts`、助眠 `sessions` 写入必须复用活动唯一编号与 `requestId` 幂等键，重复回包不得重复累计或重复授奖；晨记 `journals` 按 `account + wakeDay` 唯一并携带版本校验，跨日移动必须在同一事务/原子操作内完成且禁止覆盖已有目标日；删除优先于迟到上传回包。
3. **保存授权与撤回隔离**：`workouts`、`sessions`、`journals` 写入前均须核验当前 `saveEnabled` 与告知版本 `consentVersion`；用户关闭保存时立即停止新采集与待同步队列上传并还原已确认快照。
4. **Anti-Fake 与发布隔离红线**：
   - 浏览器原型中的 `localStorage` 模拟、20 秒合成音频循环、`clockOffset` 时钟偏移、快进按钮、模拟断网与样例身份，**严禁进入正式微信小程序包**；
   - 桌面浏览器通过不得冒充微信 iOS/Android 真机锁屏播放、来电中断、音频焦点丢失与安全区验收通过。
5. **契约先行（Contract First）**：正式后端接口、字段与错误码必须先在 `docs/04-api/` 登记（参考 PRD 第 11 章建议数据字典），缺失或冲突时提交 CCR，禁止前后端私自造字段。

## 4. 功能开关（Feature Flags）原则

- 高风险或依赖真机/外部资质验证的能力（如微信锁屏后台连续播放承诺、正式线上分析事件上报、真实微信登录与注销接口），必须挂配置开关且**默认关闭（fail-closed）**。
- 明确区分“未配置/缺省”与“显式设为 `false`”，正式发布前须在 `docs/09-deployment/` 核对开关清单与 `Q01`~`Q06` 验收结论。
