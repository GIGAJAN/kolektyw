"""Composes docs/img/obj_sheets_atlas.png: the hall props atlas scaled x2 (nearest) with every region named.
Called by tools/bake_obj_sheets.gd, or by hand: python3 godot/tools/obj_sheets_catalog.py"""
import json
import os
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
CFG = json.load(open(os.path.join(ROOT, "godot", "data", "obj_sheets.json"), encoding="utf-8"))
atlas = Image.open(os.path.join(ROOT, "godot", "materials", "obj", "hall_props.png")).convert("RGB")
S = 2
img = atlas.resize((atlas.width * S, atlas.height * S), Image.NEAREST)
draw = ImageDraw.Draw(img)
try:
    font = ImageFont.truetype("DejaVuSans.ttf", 11)
except OSError:
    font = ImageFont.load_default(11)
for name, e in CFG["regions"].items():
    x, y, w, h = e["rect"]
    draw.rectangle([x * S, y * S, (x + w) * S - 1, (y + h) * S - 1], outline=(255, 0, 255))
    tw = draw.textlength(name, font=font)
    draw.rectangle([x * S + 1, y * S + 1, x * S + tw + 5, y * S + 14], fill=(38, 34, 27))
    draw.text((x * S + 3, y * S + 2), name, fill=(232, 223, 200), font=font)
out = os.path.join(ROOT, "docs", "img", "obj_sheets_atlas.png")
img.save(out)
print("wrote", out)
