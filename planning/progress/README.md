# planning/progress — 真实验收证据归档目录

按日期与专题归档，路径约定：

```text
planning/progress/<YYYY-MM-DD>/<topic-slug>/
├── E2E-REPORT.md           # 真实联调 / 端到端测试报告（含精确命令、测试数据、通过/失败/未执行项）
├── VIS-OVERLAY.md          # 如有视觉原稿，记录页面逐项对照结论
└── screenshots/            # 关键运行截图（按需）
```

## 归档要求（Anti-Fake）
- 必须明确写清：**运行环境、哪些是真实服务、哪些是 Fixture/Mock、哪些场景尚未覆盖**；
- 禁止用旧 commit 的 CI 绿灯覆盖新 commit 的提交结果。
