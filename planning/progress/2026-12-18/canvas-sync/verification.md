# 研发画布自动同步验证

2026-12-18 · Windows · 本地 Git 工作区 · Edge 离线模式

[打开画布](../../../../docs/diagram/煤球_AI研发文件全景.html) · [查看索引](../../../../docs/diagram/煤球_AI研发文件全景.md) · [本次页面快照](../../../../docs/diagram/煤球_AI研发文件全景.png)

## 范围与结果

- 个人技能 `$sync-project-canvas` 读取文件、工作状态、任务、阻断和本地工作流配置。HTML 与 Markdown 自动生成，PNG 仅作本次快照。
- 临时仓库验证通过。Edge 离线打开页面后，任务从 W1 的受阻状态变为 W2 的完成及进行中，页面保留任务依赖视图。增删、改名、CI 变化均被收录。错误 CSV 保留上次页面，修复后恢复。无变动时输出时间保持稳定。
- 当前用户启动文件夹中的快捷方式指向本项目。停止旧进程后通过快捷方式重新启动，核实进程心跳及项目参数。未注销或重启电脑。
- 实际项目打开任务依赖页后拖动 APP-01，再新增本验证记录。约 3.9 秒后页面自动收录，文件从 209 增至 210，所在页与卡片位置不变，Markdown 同步出现本记录路径。六个视图均可切换，文件清单按最近修改排序，搜索能区分主台账与历史快照。SVG、PNG 导出均成功。
- 本地治理检查通过。AGENTS.md、WORK_STATE.md、WORK_EXECUTION_PROTOCOL.md、.ai/OWNERSHIP.md 均存在，`git diff --check` 通过，`git grep -nE '^(<{7}|={7}|>{7})' -- ':!.github/workflows/ci.yml'` 返回 1，未匹配到合并冲突标志。技能目录通过 skill-creator 的 quick_validate.py 校验。
- 本次验证不改变项目台账和业务授权，不覆盖远端 CI、服务端联调、客户端或真机验收。

## 复核与停用

在仓库根目录使用 PowerShell。测试需要 Python、PyYAML、Git、Playwright 与 Edge。最后一条命令仅用于停用时。

```powershell
$skill = Join-Path $HOME '.codex/skills/sync-project-canvas'
python -I -B -X utf8 "$skill/scripts/verify.py"
& "$skill/scripts/manage.ps1" -Root (Get-Location).Path -Profile mochi -Action status
# & "$skill/scripts/manage.ps1" -Root (Get-Location).Path -Profile mochi -Action uninstall
```

查看 status 的 active、checked、generated 与 error 字段。stop 临时停止监听，start 恢复。uninstall 停止并移除此项目的登录启动项，保留最后一版画布。
