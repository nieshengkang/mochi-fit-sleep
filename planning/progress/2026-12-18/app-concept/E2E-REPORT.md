# 煤球 App 概念稿 · 离线浏览器验证记录

2026-12-18　｜　Windows / Python 3.13.14 / Playwright 1.65.0 / Edge 159.0.4402.55 / Node.js 22.23.2

**范围**　已验证设计图集的渲染、跳页和导出。所有指标均为固定示例，未连接手环或系统健康平台，未调用微信和 Apple 登录，未注册账号或提交密码。当前没有 iOS、Android 客户端构建或真机验收结论。

## 复现命令和结果

在本目录的 `source` 子目录依次执行。构建脚本只读取已有的图标和图片，不调用原型打包脚本。

```powershell
node --check ui.js
node --check screens.js
node --check viewer.js
python -X utf8 build.py
python -X utf8 export.py
python -B -X utf8 verify.py
```

三项语法检查均为退出码 0。构建、导出、校验均为退出码 0。生成文件和界面截图见 [图集与核对说明](./VIS-OVERLAY.md)。最终校验日志如下。

```text
Preview built with 12 original IP files, 18 assets total.
iOS 20 PNGs and 2 boards
Android 20 PNGs and 2 boards
PASS 40 individual PNGs, 1170 x 2532 each. 4 boards, 1 overview. ZIP integrity OK.
PASS asset hashes 18/18, individual PNGs 40/40
Edge 159.0.4402.55
ios PASS 20 screens, min clearance 10 px
android PASS 20 screens, min clearance 20 px
ios PASS account, pairing, six workouts, gap/reconnect, report, privacy and journal navigation
android PASS account, pairing, six workouts, gap/reconnect, report, privacy and journal navigation
PASS no permission / heart only / delayed / full, keyboard and mobile menu, 4 viewports. HTTP requests and browser errors 0.
```

- 两端各 20 张设计稿。检查卡片及按钮边界、最后一个正文区块与底栏或手势条的间距、图片解码、表单不收集输入和平台文案差异。
- 在浏览器中实点登录协议、微信确认、密码注册与找回、配对和读取授权、六项运动、暂停和恢复、模拟断连和重连、慢跑报告、周趋势、账号隐私、助眠及晨记。报告只提供慢跑完整样例。表单、系统授权和部分原有功能以静态页面或说明弹层展示。
- 验证桌面 1440 × 900、1024 × 768 及移动预览 390 × 844、360 × 740。初测发现设备图外框越界、小屏旋转时缩放更新滞后。调整布局与尺寸计算后复跑通过。

## 入库前的独立复核

在临时目录从 Git 暂存内容重新执行上述命令及[夜间复核命令](./night/E2E-REPORT.md)。两版各 40 张单图均成功导出，尺寸、各自清单哈希、ZIP 完整性和浏览器交互检查通过。对照首次导出，原版 39/40、夜间 30/40 单图及 10/11 张总览图字节相同，其余包含像素差异。仓库保留首次导出的总览和索引，不保证浏览器重绘逐像素一致。

两套完整 ZIP 留在本地，未上传 Git。两端第 19、20 页共四张图在两套 ZIP 中完全相同。若需要首次导出的精确原件，请保留本地 ZIP 并在独立副本重新导出。

## 影响、风险和撤回

- 仅新增本设计目录和 [CCR-20261218-APP-01](../../../ccr/CCR-20261218-APP-01.md)。在仓库根目录执行 `git diff --exit-code HEAD -- AGENTS.md prototype assets 产品形象ip 图标精修版 docs` 返回 0，`git status --porcelain --untracked-files=no` 无输出。未修改产品规则、旧版 HTML、接口契约、Schema、Event、配置开关或业务代码。
- 此次没有原生客户端或服务端可执行变更，未运行原生单元、服务联调和架构门禁。仍需按提案验证微信回跳、账号迁移、系统权限、厂商授权、数据时效、锁屏与后台、断点补传及去重。未经批准不启用真实接入。
- 撤回时只需移除本次新增的图集目录并将提案标记为撤回，原小程序设计及数据保持不变。
