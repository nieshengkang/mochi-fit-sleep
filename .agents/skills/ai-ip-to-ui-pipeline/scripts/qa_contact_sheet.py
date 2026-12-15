"""
Generate dual-background (Light Mode + Dark Mode) visual QA contact sheets
for inspecting transparent IP PNG cutouts for white fringes, halos, or watermarks.

Usage:
    python qa_contact_sheet.py <input_dir> <output_dir>
"""
import os
import sys
from PIL import Image, ImageDraw


def make_sheet(input_dir, files, bg_color, text_color, out_path, cols=5):
    rows = (len(files) + cols - 1) // cols
    cw, ch = 360, 410
    sheet = Image.new("RGB", (cols * cw, rows * ch), bg_color)
    draw = ImageDraw.Draw(sheet)
    for i, f in enumerate(files):
        im = Image.open(os.path.join(input_dir, f)).convert("RGBA")
        im.thumbnail((320, 340), Image.Resampling.LANCZOS)
        r, c = divmod(i, cols)
        x = c * cw + (cw - im.width) // 2
        y = r * ch + (360 - im.height) // 2
        sheet.paste(im, (x, y), im)
        draw.rectangle(
            [c * cw + 4, r * ch + 4, (c + 1) * cw - 4, (r + 1) * ch - 4],
            outline=(100, 100, 110),
            width=1,
        )
        draw.text((c * cw + 10, r * ch + 370), f"{i + 1}. {f[:30]}", fill=text_color)
    sheet.save(out_path)


def main():
    if len(sys.argv) < 3:
        print("Usage: python qa_contact_sheet.py <input_dir> <output_dir>")
        sys.exit(1)

    input_dir, output_dir = sys.argv[1], sys.argv[2]
    os.makedirs(output_dir, exist_ok=True)
    files = sorted(
        f
        for f in os.listdir(input_dir)
        if f.lower().endswith((".png", ".jpg", ".jpeg", ".webp"))
    )
    if not files:
        print("No image files found in", input_dir)
        sys.exit(1)

    light_out = os.path.join(output_dir, "qa_light.png")
    dark_out = os.path.join(output_dir, "qa_dark.png")
    make_sheet(input_dir, files, (246, 247, 249), (24, 24, 27), light_out)
    make_sheet(input_dir, files, (13, 19, 36), (244, 244, 245), dark_out)
    print(f"Generated QA sheets for {len(files)} images:")
    print("  Light:", light_out)
    print("  Dark: ", dark_out)


if __name__ == "__main__":
    main()
