# 双端 App 图集与视觉复核

2026-12-18　｜　设计评审稿　｜　[可点击图集](./煤球App_双端交互图集.html)　[四屏概览](./煤球App_核心界面.png)　[40 张单页索引](./source/manifest.json)

高清 ZIP 仅在本地生成。安装 Python Playwright 和 Edge 后，进入本目录的 `source`，运行 `python -B -X utf8 export.py` 生成 `双端UI单图.zip`，再运行 `python -B -X utf8 verify.py` 校验。导出会同步更新图版与索引，建议在干净副本中运行。

用浏览器打开 HTML 即可离线查看。桌面端点左侧页名，右侧可切换系统，键盘左右键可翻页。窄屏使用顶部目录。首次展示「今日 · 访客」。从目录进入 12 页，在右侧切换实时、结束后同步和无设备三种情况。图集展示各页独立设计状态，不构成真实账户会话。

| 系统 | 01–10 登录、配对、授权 | 11–20 运动、账号、夜间 |
|---|---|---|
| iOS | [设计图 A](./screenshots/iOS_A_登录与手环.png) | [设计图 B](./screenshots/iOS_B_运动与生活.png) |
| Android | [设计图 A](./screenshots/Android_A_登录与手环.png) | [设计图 B](./screenshots/Android_B_运动与生活.png) |

## 视觉与原型的对应关系

对照项目基准图 `图标精修版/UI视觉交付总览_图标精修版.png` 逐组目查。沿用明亮暖灰、奶油色陪伴卡、琥珀按钮、薄荷绿打卡和午夜星蓝夜景。App 去掉小程序右上胶囊，仅在第 03 页微信确认场景保留。两套画板均为 390 × 844 逻辑尺寸，单图以 3 倍导出，供并排评审。平台差异包括返回键、标题位置、状态栏、登录选项和健康平台。系统控件是设计示意。

- 煤球形象直接使用 `assets/ip/` 的 12 份原图、`assets/ui/` 的 3 个运动小图及 `assets/scenes/` 的 2 份睡前场景。头像和常用图标来自 `prototype/js/icons.js`。保留原图比例，夜景按容器裁切。17 份原有 WebP 以原始字节内嵌，未重绘或换脸。放大运动小图时清晰度取决于原始分辨率。
- 新配图只有 [橙色手环](./source/band.png)，使用内置 image_gen 生成。表盘上的月牙和心率线呼应原配色。它不代表具体在售型号或兼容性承诺。
- 已查看双端全部四张图版和四屏概览，调整了报告下方间距、个人中心底栏、配对设备图边缘与夜景裁切。断连时当前心率为「—」，缺口留白，消耗与距离显示最后同步状态。
- 本次为新页面设计，没有可逐像素叠加的原生 App 基准。未进行跨设备截图像素差分或系统字号专项验收。

## 开发交接

[页面索引](./source/manifest.json) 对应每张单图的文件名、主题、系统、页面片段地址及 SHA-256。[素材清单](./source/asset-map.json) 列出原始位置与哈希。页面结构在 `source/screens.js`，组件与图形在 `source/ui.js`，通用样式和页面样式在 `source/ui.css` 与 `source/pages.css`。`source/viewer.*` 只供浏览器评审使用。按 [验证记录](./E2E-REPORT.md) 重新导出即可。

双端开发前，请依据 [变更提案](../../../ccr/CCR-20261218-APP-01.md) 和 [功能建议](./功能建议与接入条件.md) 确认兼容型号、账号归属与数据授权。实现时优先从原素材位置读取煤球图，按各自系统安全区及大字号重排布局。图集中带有样例账号、状态和计时数值，均不得进入正式应用包。

<details>
<summary>手环配图生成提示词</summary>

One crisp high-end 3D product packshot of an original slim fitness TRACKER BAND for a Chinese workout and sleep companion mobile application's device-pairing illustration, on real transparent alpha cutout. Exactly one smart wristband, connected closed loop adjustable flexible MATTE soft warm tangerine orange silicone wrist strap with a short line of neatly manufactured round sizing holes, slender vertical pill-shaped face in shiny charcoal anodised metal and seamless curved jet black front glass. A minimalist dashboard glowing delicately inside the face shows ONLY a centered thin warm amber crescent moon with one tiny four-point sparkle above a small mint-green heart pulse line. Absolutely no letters, no digits, no other designs. The display is slim, a tall soft rounded capsule, around 2.15 times as tall as wide, integrated smoothly into the band like a real sports tracker, no crown, no buttons. Hero three-quarter product view, angled slightly diagonally dynamic but upright, entire loop visible extending slightly to the upper right behind the glass face, dial front facing viewer left of center. Exquisite physical microtexture, warm softbox reflections, understated beautiful highlights, sophisticated design, clean manufacturable premium tech, entirely isolated studio object cutout at 1:1 square format with enough transparent padding for every edge. Large, every part in focus, no drop shadow on ground. No other product, no wrist, no hands, no character, no face, no cat, no environment, no background, no gray solid fill, no text, no watermark, no brand logos, no frame or written instructions, no checkerboard.

</details>
