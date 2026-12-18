# APP-03 验证记录 · 会话与记录契约评审草案

- **日期**：2026-12-18
- **分支 / Worktree**：`feat/APP-03-session-records-contract`（`F:\chongwu\wt-app-03`）
- **交付物**：[CCR-20261218-APP-03-session-records-contract.md](../../../ccr/CCR-20261218-APP-03-session-records-contract.md)

## 1. 检查命令与结果

```powershell
# 在 F:\chongwu\wt-app-03 执行
python -c "import pathlib, re; p=pathlib.Path('planning/ccr/CCR-20261218-APP-03-session-records-contract.md'); links=re.findall(r'\]\(([^)]+)\)', p.read_text(encoding='utf-8')); missing=[l for l in links if not (p.parent/l).exists()]; print('links:', len(links), 'missing:', missing); assert not missing"
git diff --check
git status --short
```

- 文档内部相对链接检查：`links: 3 missing: []`（全部有效，退出码 `0`）；
- 本任务仅新增 `planning/ccr/CCR-20261218-APP-03-session-records-contract.md` 与本记录，未修改 `docs/03-database/`、`docs/04-api/`、`docs/00-ssot/`、`docs/01-prd/` 或任何代码目录。

## 2. 覆盖与未批准项声明

- 已逐项核对 `PRD §10–11`、`Q02`、`Q03`、`Q04` 与 `G0`（包含 6 项运动/3 档助眠/6 件装扮枚举、北京时间 `[start, end)`、`requestId` 幂等、撤回竞态、`A03` 单条例外、`star_trophy` 原子唯一授奖、晨记原子跨日移动、删除优先、装扮独立于 `saveEnabled`、8 大并发时序 `T1~T8`）。
- **门禁声明**：`2026-12-18` 已获人工 CTO 批复 `GC`（基础会话与记录域）及 `Q02`（可配置注销 SLA 默认 `15` 个工作日）/ `Q04`（服务端无硬上限，客户端 `APP-14` 增加 `>16h` 非阻断温柔提醒），正式基线由契约所有者落盘至主仓库 `docs/03-database/01-SCHEMA-会话与核心记录-v1.0.md`、`docs/04-api/01-SESSION-RECORDS-Contract-v1.0.md` 与 `docs/04-api/openapi.yaml`；本分支严格遵守 `APP-03` 文件边界未直接修改 `docs/` 目录。登录扩展（微信/密码/Apple）需随 `GI + GC` 另批，手环/健康平台扩展需随 `GH + GC` 另批。
