# 煤球 App 夜间模式设计图 · 2026-12-18

[原版与夜间对照](./煤球App_夜间模式.html)　[核心界面](./夜间模式_核心界面.png)　[四大主页](./夜间模式_四大主页.png)　[高清单图索引](./source/manifest.json)

高清 ZIP 仅在本地生成。安装 Python Playwright 和 Edge 后，进入本目录的 `source`，运行 `python -B -X utf8 render.py` 生成 `夜间模式_双端40张单图.zip`。导出会同步更新图版与索引，建议在干净副本中运行。

| 平台 | 登录、配对、权限与今日 | 运动、报告、账号与睡前 |
|---|---|---|
| iOS | [01–10](./screenshots/iOS_A_夜间登录与手环.png) | [11–20](./screenshots/iOS_B_夜间运动与生活.png) |
| Android | [01–10](./screenshots/Android_A_夜间登录与手环.png) | [11–20](./screenshots/Android_B_夜间运动与生活.png) |

借用原有午夜星蓝 #0D1324、琥珀金 #FFCF76、薄荷绿 #7AE4BE 与淡紫 #C7B2FF，心率读数用 #FF8396。第 01–18 页提供晚间场景样例，19–20 页保留原助眠与晨记夜景。界面时刻为静态示例。右侧或移动端顶部可对照原版，第 16 页「主题模式」也可切换。该切换仅作用于本次预览，不改变系统设置，不写账号。

## 复查记录

在本目录的 `source` 子目录执行以下命令。构建依赖上一版离线 HTML，导出与回归脚本复用上级图集中的工具，运行图集本身无需安装依赖。

```powershell
node --check night.js
python -B -X utf8 build.py
python -B -X utf8 render.py
python -B -u -X utf8 test_night.py
python -B -X utf8 test_night.py --archive
```

以上命令退出码均为 0。Windows Edge 159.0.4402.55 离线浏览器检查结果如下。

- 双端各 20 页。iOS 正文与底栏最小间距 10 px，Android 20 px。4 种视口布局、主题切换、授权勾选、暂停状态、六项运动及断连重连示例均通过，未捕获 HTTP 请求或脚本错误。
- 共 6 张总览图、40 张 1170 × 2532 单图。单图索引见 [manifest.json](./source/manifest.json)。完成尺寸、哈希、压缩包 CRC 和双端图版目查。对比原有素材哈希，17 份 WebP 与 1 张手环 PNG 保持一致。
- 原图集目录中 23 个原有文件 SHA-256 均未改变。仓库根目录执行 `git diff --exit-code HEAD -- AGENTS.md prototype assets 产品形象ip 图标精修版 docs` 返回 0。
- 仅交付独立视觉设计与浏览器演示。未更改业务规则、接口、数据库、事件、开关或应用包。未进行原生 App、微信、真实手环、系统主题联动和真机亮度验收。若撤回本次设计，移除本 night 目录即可，不影响原版。
