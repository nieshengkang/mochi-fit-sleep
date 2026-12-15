"""
Optimize transparent IP PNGs into uniform 512x512 bottom-baseline-aligned WebPs
and full-bleed scene banners into 750px-wide retina WebPs for WeChat Mini-Programs.

Usage:
    python optimize_miniprogram_assets.py --ip-dir <raw_png_dir> --out-ip <out_ip_dir> [--scene-dir <raw_scene_dir> --out-scene <out_scene_dir>]
"""
import argparse
import json
import os
from PIL import Image


def process_ip_cutouts(raw_dir, out_dir, canvas_size=512, margin=24, quality=85):
    os.makedirs(out_dir, exist_ok=True)
    manifest = []
    total_raw_kb = 0.0
    total_webp_kb = 0.0
    max_inner = canvas_size - margin * 2

    for fname in sorted(os.listdir(raw_dir)):
        if not fname.lower().endswith(".png"):
            continue
        src = os.path.join(raw_dir, fname)
        raw_kb = os.path.getsize(src) / 1024
        total_raw_kb += raw_kb

        im = Image.open(src).convert("RGBA")
        bbox = im.getbbox()
        if bbox:
            im = im.crop(bbox)
        im.thumbnail((max_inner, max_inner), Image.Resampling.LANCZOS)

        canvas = Image.new("RGBA", (canvas_size, canvas_size), (0, 0, 0, 0))
        x = (canvas_size - im.width) // 2
        y = canvas_size - margin - im.height  # consistent feet baseline
        canvas.paste(im, (x, y), im)

        stem = os.path.splitext(fname)[0]
        dst = os.path.join(out_dir, f"{stem}.webp")
        canvas.save(dst, "WEBP", quality=quality, method=6)
        webp_kb = os.path.getsize(dst) / 1024
        total_webp_kb += webp_kb

        manifest.append(
            {
                "id": stem,
                "source_png": fname,
                "webp": f"{stem}.webp",
                "size": f"{canvas_size}x{canvas_size}",
                "webp_size_kb": round(webp_kb, 1),
            }
        )
        print(f"[IP] {fname:28s} | {raw_kb:7.1f}KB -> {webp_kb:5.1f}KB")

    with open(os.path.join(out_dir, "manifest.json"), "w", encoding="utf-8") as f:
        json.dump(manifest, f, ensure_ascii=False, indent=2)
    print(f"[IP TOTAL] {total_raw_kb / 1024:.2f}MB -> {total_webp_kb:.1f}KB")


def process_scenes(raw_dir, out_dir, target_width=750, quality=85):
    os.makedirs(out_dir, exist_ok=True)
    manifest = []
    for fname in sorted(os.listdir(raw_dir)):
        if not fname.lower().endswith((".png", ".jpg", ".jpeg")):
            continue
        src = os.path.join(raw_dir, fname)
        im = Image.open(src).convert("RGB")
        w, h = im.size
        if w > target_width:
            im = im.resize((target_width, int(h * target_width / w)), Image.Resampling.LANCZOS)
        stem = os.path.splitext(fname)[0]
        dst = os.path.join(out_dir, f"{stem}.webp")
        im.save(dst, "WEBP", quality=quality, method=6)
        webp_kb = os.path.getsize(dst) / 1024
        manifest.append(
            {
                "id": stem,
                "source": fname,
                "webp": f"{stem}.webp",
                "size": f"{im.width}x{im.height}",
                "webp_size_kb": round(webp_kb, 1),
            }
        )
        print(f"[SCENE] {fname:25s} | {w}x{h} -> {im.width}x{im.height} ({webp_kb:.1f}KB)")

    with open(os.path.join(out_dir, "manifest.json"), "w", encoding="utf-8") as f:
        json.dump(manifest, f, ensure_ascii=False, indent=2)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--ip-dir", help="Directory containing transparent IP PNGs")
    parser.add_argument("--out-ip", help="Output directory for 512x512 WebP IP assets")
    parser.add_argument("--scene-dir", help="Optional directory containing full-bleed scene banners")
    parser.add_argument("--out-scene", help="Optional output directory for 750px WebP scene banners")
    args = parser.parse_args()

    if args.ip_dir and args.out_ip:
        process_ip_cutouts(args.ip_dir, args.out_ip)
    if args.scene_dir and args.out_scene:
        process_scenes(args.scene_dir, args.out_scene)


if __name__ == "__main__":
    main()
