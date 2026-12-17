"""将当前原型、图标及运行资源打包到图标精修版。只依赖 Python 3 标准库。"""
from pathlib import Path
from base64 import b64encode
import json
import re

SRC = Path(__file__).resolve().parent
ROOT = SRC.parent
MEDIA = ROOT / "assets"
DELIVERY = ROOT / "图标精修版" / "煤球运动睡眠助手.html"


def text(path):
    return path.read_text(encoding="utf-8-sig")


def bundle_assets():
    items = {}
    for manifest in sorted(MEDIA.glob("*/manifest.json")):
        for row in json.loads(text(manifest)):
            path = ROOT / (row.get("miniprogram_webp") or row["loop_mp4"])
            key = path.relative_to(MEDIA).as_posix()
            mime = {".webp": "image/webp", ".mp4": "video/mp4"}[path.suffix]
            items[key] = "data:" + mime + ";base64," + b64encode(path.read_bytes()).decode("ascii")
    return items


def build():
    items = bundle_assets()
    page = text(SRC / "index.html")
    styles = re.findall(r'<link rel="stylesheet" href="([^"]+)">', page)
    scripts = re.findall(r'<script defer src="([^"]+)"></script>', page)
    for href in styles:
        css = re.sub(r"\.\./\.\./assets/([\w/]+\.webp)", lambda m: items[m[1]], text(SRC / href))
        page = page.replace(f'<link rel="stylesheet" href="{href}">', f"<style>\n{css}\n</style>")
    page = page.replace("../assets/ip/ip_master.webp", items["ip/ip_master.webp"])
    page = re.sub(r'(?m)^ *<script defer src="[^"]+"></script>\n?', "", page)
    bootstrap = "window.MochiApp={embedded:" + json.dumps(items, separators=(",", ":")) + "};"
    code = "\n".join(text(SRC / src) for src in scripts)
    for key in re.findall(r"""[.]asset\(['"]([\w/.]+)['"]\)""", code):
        if key not in items:
            raise ValueError(f"Missing packaged asset: {key}")
    page = page.replace("</body>", f"<script>\n{bootstrap}\n{code}\n</script>\n</body>")
    if re.search(r'(src|href)="(?:css/|js/|\.\./)', page):
        raise ValueError("Offline build still has external dependencies")
    DELIVERY.parent.mkdir(exist_ok=True)
    DELIVERY.write_bytes(page.encode("utf-8"))
    print(f"Packaged {len(items)} assets, {len(scripts)} scripts and {len(styles)} stylesheets.")


if __name__ == "__main__":
    build()
