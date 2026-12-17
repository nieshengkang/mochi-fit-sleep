# 煤球运动睡眠助手（mochi-fit-sleep）

一款围绕原创 IP「煤球」打造的昼夜双主题轻量运动与睡前助眠微信小程序。

## 已有交付资产索引（图标精修版）

- **交互原型（单文件离线可打开）**：[图标精修版/煤球运动睡眠助手.html](图标精修版/煤球运动睡眠助手.html)（源码在 [prototype/](prototype/)，构建脚本 `python prototype/build.py`）
- **产品需求文档**：[图标精修版/PRD_煤球运动睡眠助手_V1.0.md](图标精修版/PRD_煤球运动睡眠助手_V1.0.md) · [带截图离线阅读版](图标精修版/PRD_煤球运动睡眠助手_图标精修版.html)
- **UI 视觉交付总览**：[图标精修版/UI视觉交付总览_图标精修版.png](图标精修版/UI视觉交付总览_图标精修版.png)
- **视觉资产库**：[assets/](assets/)（生产级 WebP / MP4）与 [产品形象ip/](产品形象ip/)（设计原图）

## AI Coding 协作治理架构

本项目复用 `ai-coding-starter` 工程治理体系，解决多 AI 协作中的**越写越偏、上下文失忆、并发互踩、虚假完成**四大问题：

- [WORK_STATE.md](WORK_STATE.md)：一页纸项目当前真相源（唯一进度入口）
- [AGENTS.md](AGENTS.md)：所有 AI 执行前必读的项目红线、产品硬规则与技术基线
- [WORK_EXECUTION_PROTOCOL.md](WORK_EXECUTION_PROTOCOL.md)：宏观波次（`W0~W4`）与审批门禁协议
- [HUMAN-CTO-GUIDE.md](HUMAN-CTO-GUIDE.md)：人类决策者操作手册与沟通规范
- [planning/AI_TEAM_OPERATING_MODEL.md](planning/AI_TEAM_OPERATING_MODEL.md)：多角色协作与 Worktree 隔离模型
- [docs/README.md](docs/README.md)：文档目录与权威层级（`SSOT > PRD > 技术基线 > DB > API > 测试 > 工程`）
- [START-NEW-PROJECT.md](START-NEW-PROJECT.md)：启动清单参考

## 下一步启动方式

待完成技术栈拍板与分支初始化后，可直接将 [FIRST-PROMPT.md](FIRST-PROMPT.md) 发送给主控 AI 执行 `W0` 基线校验与需求拆解。
