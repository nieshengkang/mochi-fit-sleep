"""
Render a high-resolution two-row commercial UI showcase board from a folder of
numbered 9:16 UI screens (and optional manifest.json).

Usage:
    python build_ui_showcase.py <design_refs_dir> <output_png> [--title "App UI Delivery"] [--subtitle "..."] [--row1-count 5]
"""
import argparse
import json
import os
from PIL import Image, ImageDraw, ImageFilter, ImageFont


def get_font(size, bold=False):
    candidates = [
        r"C:\Windows\Fonts\msyhbd.ttc" if bold else r"C:\Windows\Fonts\msyh.ttc",
        r"C:\Windows\Fonts\simhei.ttf",
        "/System/Library/Fonts/PingFang.ttc",
        "/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc",
    ]
    for c in candidates:
        if os.path.exists(c):
            return ImageFont.truetype(c, size)
    return ImageFont.load_default()


def round_corners(im, radius):
    mask = Image.new("L", im.size, 0)
    draw = ImageDraw.Draw(mask)
    draw.rounded_rectangle([(0, 0), im.size], radius=radius, fill=255)
    out = im.convert("RGBA")
    out.putalpha(mask)
    return out


def load_items(design_dir):
    manifest_path = os.path.join(design_dir, "manifest.json")
    if os.path.exists(manifest_path):
        with open(manifest_path, "r", encoding="utf-8") as f:
            return json.load(f)
    items = []
    for fname in sorted(os.listdir(design_dir)):
        if fname.lower().endswith((".png", ".jpg", ".jpeg", ".webp")):
            stem = os.path.splitext(fname)[0]
            items.append({"file": fname, "title": stem, "role": "UI Screen", "route": ""})
    return items


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("design_dir")
    parser.add_argument("output_png")
    parser.add_argument("--title", default="全套商业级 UI 视觉交付总览")
    parser.add_argument("--subtitle", default="IP 反向驱动设计系统 · 9:16 高保真移动端视觉规范")
    parser.add_argument("--row1-count", type=int, default=5)
    args = parser.parse_args()

    items = load_items(args.design_dir)
    if not items:
        raise SystemExit("No UI screens found in " + args.design_dir)

    row1 = items[: args.row1_count]
    row2 = items[args.row1_count :]
    has_row2 = len(row2) > 0

    card_w, card_h, gap = 396, 704, 60
    max_cols = max(len(row1), len(row2), 1)
    W = max(2200, max_cols * card_w + (max_cols - 1) * gap + 200)
    H = 1980 if has_row2 else 1120

    board = Image.new("RGBA", (W, H), (242, 244, 248, 255))
    draw = ImageDraw.Draw(board)

    f_title = get_font(52, bold=True)
    f_sub = get_font(26, bold=False)
    f_sec = get_font(28, bold=True)
    f_cap = get_font(23, bold=True)
    f_tag = get_font(19, bold=False)

    draw.text((100, 56), args.title, fill=(24, 24, 27, 255), font=f_title)
    draw.text((100, 126), args.subtitle, fill=(113, 113, 122, 255), font=f_sub)

    def draw_row(row_items, start_y, label):
        draw.text((100, start_y - 52), label, fill=(39, 39, 42, 255), font=f_sec)
        total_w = len(row_items) * card_w + (len(row_items) - 1) * gap
        start_x = (W - total_w) // 2
        for idx, item in enumerate(row_items):
            x = start_x + idx * (card_w + gap)
            y = start_y
            shadow = Image.new("RGBA", (card_w + 40, card_h + 40), (0, 0, 0, 0))
            sdraw = ImageDraw.Draw(shadow)
            sdraw.rounded_rectangle([(20, 20), (card_w + 20, card_h + 20)], radius=32, fill=(15, 23, 42, 34))
            shadow = shadow.filter(ImageFilter.GaussianBlur(14))
            board.alpha_composite(shadow, (x - 20, y - 10))

            img = Image.open(os.path.join(args.design_dir, item["file"])).convert("RGBA")
            img = img.resize((card_w, card_h), Image.Resampling.LANCZOS)
            img = round_corners(img, 28)
            board.alpha_composite(img, (x, y))
            draw.rounded_rectangle([(x, y), (x + card_w, y + card_h)], radius=28, outline=(226, 232, 240, 220), width=2)
            draw.text((x + 6, y + card_h + 16), item.get("title", item["file"]), fill=(24, 24, 27, 255), font=f_cap)
            meta = " · ".join(p for p in [item.get("role", ""), item.get("route", "")] if p)
            if meta:
                draw.text((x + 6, y + card_h + 48), meta, fill=(113, 113, 122, 255), font=f_tag)

    draw_row(row1, 255, f"核心主流程页面（{len(row1)} 页）")
    if has_row2:
        draw_row(row2, 1130, f"核心二级业务页面（{len(row2)} 页）")

    board.convert("RGB").save(args.output_png, "PNG", optimize=True)
    print("Saved showcase board:", args.output_png)


if __name__ == "__main__":
    main()
