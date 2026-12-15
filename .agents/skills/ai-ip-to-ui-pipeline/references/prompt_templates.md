# AI IP-to-UI Reusable Prompt Templates

Replace all `{{placeholders}}` with your target product domain, mascot species, color hex codes, and page copy.

---

## 1. Master IP Key Visual (Original Redesign & Copyright Deduplication)

```text
请基于参考图的视觉神韵，帮我原创设计一款用于「{{产品名称/类型}}微信小程序」的品牌吉祥物 IP 主形象（去除原图所有文字、水印与海报排版，重构为 100% 商业原创角色）：

[角色DNA] An original cute 3D chibi {{角色物种}} mascot character, 2-head-tall blind box toy proportion, {{标志性轮廓特征}}, chubby compact body.
[面部与辨识度] Signature {{眼神与标志表情}} in {{品牌主色名称与HEX}}, subtle tonal gradient on the face so facial features stay super clear at small UI sizes.
[专属锚点] Wearing a sleek minimalist {{产品专属核心配件，如发光弯月项圈/运动护腕}} (subtle {{产品气质}} vibe).
[材质与光影] Soft flocked plush texture mixed with clean matte vinyl finish (clean edges, no messy loose fibers), studio softbox lighting, subtle {{轮廓光颜色}} rim light around the silhouette to keep edges crisp on both light and dark UI.
[构图与交付] Full body front view, sitting/standing cutely, centered on a pure solid off-white background (#F7F8FA), Pop Mart & Apple aesthetic, 8k octane render, no text, no watermark.
```

---

## 2. Character Turnaround Sheet (`16:9` 2K)

```text
请严格锁定定稿 {{角色名}} IP 形象（保持头身比、造型、专属配件与材质 100% 一致），生成标准商业三视图：

Character turnaround reference sheet of the exact same 3D chibi {{角色物种}} mascot, showing 3 consistent orthographic views side by side: Front view, Side profile view, and Back view. Same soft flocked plush + matte vinyl texture, consistent studio softbox lighting and subtle rim light, pure light grey neutral background (#F0F2F5), commercial IP bible layout, no text.
```

---

## 3. Business-Mapped 2×2 Action Grid (`1:1` `2048×2048`)

```text
请严格保持定稿 {{角色名}} IP 的外观一致性，生成一张 2x2 网格的「{{业务场景名}}」IP 动作集，每个动作独立居中、留白充足，【打破默认端坐姿势，做出明显动态与大号道具区分】：
1. (Top-left) {{状态1名称}}：{{具体动作 + 醒目道具 + 表情}}
2. (Top-right) {{状态2名称}}：{{具体动作 + 醒目道具 + 表情}}
3. (Bottom-left) {{状态3名称}}：{{具体动作 + 醒目道具 + 表情}}
4. (Bottom-right) {{状态4名称}}：{{具体动作 + 醒目道具 + 表情}}

Consistent 3D soft flocked plush + matte vinyl style, crisp studio lighting, subtle rim light on edges, pure solid white background, clean edges for easy PNG layer extraction, no text.
```

> **Anti-Pose-Locking Fallback**: If a 2×2 grid still repeats the sitting pose, split into individual `1024×1024` single-pose prompts and explicitly include `DO NOT keep the default sitting pose` + prop scale (e.g., `hugging a large pillow half its body size` or `lying flat curled up`).

---

## 4. Seamless Infinite Micro-Animation Prompt (Start Frame = End Frame, `720p`)

```text
Subtle seamless looping animation, the {{角色描述}} gently breathes with soft natural motion and {{微动作：slow peaceful blinking / gentle warm bounce}}, {{道具光效：glowing charm softly pulses}}, static locked camera, keep background completely unchanged, zero distortion.
```

---

## 5. High-Fidelity Main UI Screen Formula (`9:16` `1152×2048`)

*Attach: Target IP asset (+ finalized Home screen when generating subsequent tabs to enforce design-system consistency).*

```text
Design a high-fidelity WeChat Mini-Program {{页面英文定位}} UI screen (mobile 9:16 vertical flat straight-on UI view, no 3D phone mockup frame), featuring the attached {{角色名}} IP.

[Style & Aesthetic] {{风格对标，如 Apple Health meets Headspace minimalist cozy-tech UI}}, Bento Grid modular card layout, generous whitespace, Figma commercial quality.
[Color System] {{浅色或深色底色HEX}}, {{卡片背景HEX与24px圆角及投影/玻璃描边}}, {{文字色HEX}}, primary brand accent {{主强调色HEX}}, secondary accents {{辅助功能色HEX}}.
[Top-to-Bottom Information Architecture]
1. Top Bar: Left title "{{页面标题}}" + date/sublabel, reserve clean top-right safe area for WeChat Mini-Program capsule button (··· | ◉).
2. Hero Section: {{明确指定IP摆放位置、气泡文案、核心大指标}}.
3. Core Modules: {{按行拆解 Bento 卡片、图表类型、按钮文案}}.
4. Bottom Floating Tab Bar: 4 clean minimalist icons ({{Tab1 / Tab2 / Tab3 / Tab4}}, with {{当前Tab}} highlighted).

[中文UI强制规范] 界面文字 100% 使用清晰工整的现代简体中文（苹方风格）与锐利数字，无英文占位词、无错别字乱码。
```

---

## 6. In-Place Zero-Destruction Chinese Localization Prompt (原地无损汉化)

*Attach: ONLY the single finished English UI screen (`9:16` 2K).*

```text
请严格保留参考图中 100% 相同的 UI 排版布局、配色、卡片圆角、图标、数字样式和 IP 形象，【仅将画面中的所有英文文字精准汉化为清晰、工整、无乱码的现代简体中文（苹方无衬线风格）】，对照替换如下：
- "{{英文原词1}}" → "{{中文目标词1}}"
- "{{英文原词2}}" → "{{中文目标词2}}"
- 底部导航栏 4 个标签 → "{{Tab1 / Tab2 / Tab3 / Tab4}}"
- 删除背景中多余的零碎英文装饰小字，保持画面纯净。
要求：所有中文字体锐利清晰、字号层级与原图严格对齐，禁止出现任何残留英文单词或错别字乱码。
```

---

## 7. Secondary Sub-Page UI Prompt Template (`9:16` `1152×2048`)

*Attach: Same-theme finalized Main Screen (locks Design Tokens) + Target IP / Scene Banner.*

```text
请严格延续参考图中微信小程序的视觉设计系统、底色（{{底色HEX}}）、大圆角卡片与强调色（{{主色HEX}}），设计一个「{{二级页名称}}」二级子页面（9:16 竖屏平面正视图，无手机边框，【底部不要放主 Tab 导航栏】）：

[从上到下信息架构]
1. 顶部导航栏：左侧极简返回箭头 "<" + 居中/左侧标题 "{{页面标题}}"，右上角预留微信小程序胶囊按钮（··· | ◉）。
2. 核心视觉/舞台区：{{描述IP动态状态或全幅场景头图平滑渐隐融合底色}}。
3. 核心数据/交互区：{{具体模块：计时环 / 混音滑块 / 2x2指标网格 / 装扮道具网格}}。
4. 底部专属操作栏：{{聚焦当前任务的主按钮，如暂停/结束、定时/播放、分享海报、保存装扮}}。

所有文字必须 100% 为清晰工整的现代简体中文（苹方风格）与锐利数字，零英文残留、零错别字，Figma 商业交付级质感。
```

---

## 8. Stage 5 Zero-Credit Code / Prototype Handoff Prompt Template

```markdown
请在当前工作区 `{{项目根目录}}` 中，为「{{产品名}}」微信小程序打造一套 1:1 像素级还原、全链路零死链的高保真交互原型 / 小程序源码：

1. **必读本地视觉稿与真实资产**（禁止占位灰块或外链假图）：
   - 视觉稿目录：`{{design_refs路径}}`（含 `manifest.json` 与 `01`~`0N` 全套高清 PNG）
   - 透明 IP 瘦身包：`{{assets/ip路径}}/*.webp`
   - 场景头图瘦身包：`{{assets/scenes路径}}/*.webp`
2. **Design Tokens & 视觉瑕疵自动修正**：
   - 浅色模式：`{{浅色Token}}`；深色模式：`{{深色Token}}`
   - 修正以下视觉稿中的已知 AI 微瑕疵：{{列出审图时发现的错字/多余符号}}
   - 统一主 Tab 图标风格；二级页顶部 `<` 返回且无底部 Tab 栏；保留微信胶囊安全区。
3. **全链路交互规格**：
   - 逐页列出每个按钮跳转、底部半屏弹窗（Bottom Sheet）、真实动态交互（倒计时/滑块/换装/状态切换）及空状态/报错态预览入口。
4. **交付验证**：启动本地预览并逐页校验本地 WebP 加载、对比度、零报错与零死链。
```
