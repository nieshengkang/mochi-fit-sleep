---
name: ai-ip-to-ui-pipeline
description: >-
  End-to-end 0-to-1 commercial IP mascot and high-fidelity mobile/WeChat Mini-Program
  UI design workflow powered by Lovart.art and AI design agents. Use when the user wants
  to turn a raw reference character or product idea into original commercial IP deliverables
  (master key visual, turnaround sheet, emotion/business state cutouts, scene banners),
  derive a cohesive light/dark design system, generate consistent Chinese high-fidelity
  UI screens (main tabs + core secondary pages), run automated asset QA/WebP optimization,
  build a portfolio showcase board, or hand off visual assets for 1:1 code restoration.
---

# AI IP-to-UI Commercial Design Pipeline (0 → 1)

This skill encodes a battle-tested, Art-Director-grade workflow for taking a 0-foundation creator from a single reference image or product concept all the way to a commercial IP asset library, cohesive dual-theme UI suite, and developer-ready handoff package using **Lovart.art** (or similar AI Design Agents) plus local Python automation.

---

## Core Workflow (6 Stages)

### Stage 0: Reference Diagnosis & Commercial Copyright Deduplication
Before generating anything, inspect the user's reference image(s) and diagnose 3 commercial risks:
1. **Copyright / Watermark Redline**: Never crop or reuse reference posters directly. Redesign into a 100% original character by locking a clean proportion (e.g., 2-head-tall blind box chibi) and adding **2–3 proprietary product anchors** (accessories tied to the product domain).
2. **Small-Screen Legibility**: Convert overly fuzzy/messy textures into clean **soft flocked plush + matte vinyl** so silhouettes stay crisp at `48px–120px`.
3. **Dark-Mode Visibility Trap**: For dark-colored characters, mandate a subtle warm/accent **rim light (轮廓光)** so the silhouette pops cleanly against dark-mode UI surfaces.

---

### Stage 1: Structured Prompt Architecture & Resolution Matrix
Never let the user write vague "wishful" prompts. Always use the two structured formulas in [prompt_templates.md](./references/prompt_templates.md):
* **Formula A (IP Asset — 6 Elements)**: Core DNA & anchors + Proportion/Pose (explicitly breaking default sitting pose when needed) + Props + Material/Rim Light + Viewpoint + Clean Background.
* **Formula B (UI Screen — 7 Elements)**: Platform/Safe Area (e.g., WeChat Mini-Program `9:16` + top-right capsule safe area) + Aesthetic Benchmark + 60-30-10 Color System + Top-to-Bottom Information Architecture + IP Integration + Component Geometry + Flat Front-Facing Mockup constraint.

#### Resolution & Aspect Ratio Iron Rules (Quality vs. Credit Efficiency)
| Deliverable | Aspect Ratio | Recommended Size | Why |
| :--- | :---: | :---: | :--- |
| Master IP Key Visual | `1:1` | `2048 × 2048` (2K) | Project master, splash screen & avatar source |
| Turnaround Sheet (Front/Side/Back) | `16:9` | `2048 × 1152` (2K) | Wide breathing room for 3 orthographic views |
| 2×2 State Grid (4 poses) | `1:1` | **`2048 × 2048` (2K)** | Must be 2K so each split pose is `1024×1024` |
| 1×2 System States (Empty/Error) | `16:9` | `2048 × 1152` (2K) | Splits cleanly into two `1024×1024` cutouts |
| Single Standalone Pose / Scene | `1:1` or `3:4` | `1024` tier | Sufficient for `@3x` mobile UI cards; saves credits |
| Mobile / Mini-Program UI Screens | **`9:16`** | **`1152 × 2048` (2K)** | Matches `375×812` (`@3x` = `1125×2000`) |

---

### Stage 2: Commercial IP Deliverables in Lovart.art
Guide the user step-by-step and review outputs at each checkpoint:
1. **Master Key Visual**: Lock the winning original character into Lovart's Brand Kit / Reference Anchor.
2. **Turnaround Sheet**: Orthographic Front / Side / Back sheet to anchor proportions.
3. **Business-Mapped State Matrix** (NOT generic emojis — map every pose to a real UX state):
   * Core Domain States (e.g., 4 active states + 4 companion/mood states).
   * System States (Empty state + Error/Network state).
   * **Anti-Pose-Locking Rule**: If a 2×2 grid causes the AI to lazily repeat the default sitting pose and drop props, switch to single-image generation with explicit pose-breaking directives and large prop scale.
4. **Immersive Scene Hero Banners (Dual-Track Asset Strategy)**:
   * Keep transparent cutout stickers for cards/modals/badges.
   * For atmospheric pages (e.g., Dark Mode player, Reports, Splash), generate **full-bleed scene banners with built-in lighting** and **DO NOT remove their backgrounds**—blend their bottom edge smoothly into the UI background color instead.
5. **Credit-Saving Motion Loops (Optional)**:
   * Save Lovart credits for UI layouts. Generate 3–5s subtle breathing loops on daily-free platforms (Jimeng/Seedance, Kling, Hailuo, Vidu) at `720p`, placing the **exact same image in both Start Frame and End Frame** for 100% seamless infinite loops.

---

### Stage 3: Automated Asset QA, Dev Naming & Mini-Program Packaging
Have the user extract transparent RGBA layers (Lovart **Extract Layer** cleanly strips backgrounds and platform watermarks) into a local raw folder, then run local verification & engineering scripts:
1. **Dual-Mode Visual QA**: Run [qa_contact_sheet.py](./scripts/qa_contact_sheet.py) to render every exported cutout on both Light (`#F6F7F9`) and Dark (`#0D1324`) backgrounds. Inspect the generated sheets with `read_file` to verify zero white halos, zero watermarks, and remove any blank `_base.jpg` residue.
2. **Standardize Naming & Compress for Production**: Run [optimize_miniprogram_assets.py](./scripts/optimize_miniprogram_assets.py) to:
   * Rename assets to lowercase `snake_case` (`ip_<category>_<state>.png` / `scene_<name>.jpg`).
   * Tight-crop and normalize transparent IP cutouts onto a **`512×512` bottom-baseline-aligned canvas** (prevents characters from jumping/resizing when states switch in UI) and export compressed **WebP (`< 50KB` each)**.
   * Resize full-bleed scene banners to `750px` wide (`@2x` mini-program full width) WebP (`< 80KB` each).
   * Generate `manifest.json` indexes.

---

### Stage 4: IP-Driven Design System & Full-Link Chinese UI Generation
1. **Derive Design Tokens from the IP**:
   * Follow the **60-30-10 Color Rule** (60% neutral canvas, 30% elevated card surface, 10% primary accent sampled directly from the IP's signature eyes/accessory).
   * Align Dark Mode background hex with the actual sky/backdrop tone of the scene banners (e.g., midnight blue `#0D1324` instead of pure `#000000`) for seamless gradient feathering.
   * Match corner geometry to IP silhouette (e.g., `24px` cards, `999px` pill CTAs for round cute mascots).
2. **WeChat Mini-Program UX Architecture (3-Tier Clickable Audit)**:
   * **Compliance**: Never gate app entry with a forced full-screen login; always include a `先逛逛` (Browse First) skip path and trigger login on action/profile.
   * **Tier 1 (Main Flow)**: Welcome/Login + 3–4 Bottom Tab pages. Always attach the finalized Home screen alongside the IP asset as reference when generating pages 2–5 to lock visual consistency.
   * **Tier 2 (Core Secondary Pages)**: Audit every clickable CTA (`>`). Only design dedicated secondary screens for high-value interactive flows; **secondary screens MUST omit the bottom Tab Bar** and use a top-left `<` Back button + focused bottom action bar.
   * **Tier 3 (Bottom Sheets / Modals)**: Time pickers, theme switches, device sync, and legal text should be handled as Bottom Sheets in code—never waste AI credits drawing full screens for them.
3. **Zero-Destruction Chinese Localization (原地无损汉化法)**:
   * If English UI screens already achieved 95+ layout quality, **DO NOT regenerate from scratch**.
   * Select each finished English screen individually in Lovart (`9:16` 2K) and run an exact **1-to-1 English-to-Simplified-Chinese copy mapping prompt** (see [prompt_templates.md](./references/prompt_templates.md)) to lock 100% of the layout while replacing text cleanly.
   * Inspect all localized PNGs via `read_file` to log minor AI typos for automatic cleanup during code handoff (no need to burn credits regenerating for a 1-character typo).

---

### Stage 5: Portfolio Packaging & 0-Credit Code Handoff
1. **Number & Index All Screens**: Rename final UI PNGs sequentially (`01_...png` to `0N_...png`) with a `manifest.json` mapping routes and themes.
2. **Build Commercial Showcase Board**: Run [build_ui_showcase.py](./scripts/build_ui_showcase.py) to stitch all screens into a high-res gallery presentation PNG, then inspect with `read_file`.
3. **Local 1:1 Code Handoff (0 AI Design Credits)**:
   * Do **NOT** require PSD exports or paid design-platform MCP integrations for code restoration—local high-res PNG visual refs + locally extracted WebP assets give higher fidelity at zero extra cost.
   * Provide the user with a structured handoff prompt (template in [prompt_templates.md](./references/prompt_templates.md)) listing exact local paths, Design Tokens, micro-typo fixes, and zero-dead-link interactive specs for building either a runnable HTML/CSS/JS mobile prototype, WeChat Mini-Program (`WXML/WXSS`), or UniApp/Taro project.
