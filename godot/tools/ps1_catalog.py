"""Composes docs/img/ps1_pack.png: every PS1 pack texture tiled 2x2, scaled up with nearest, its name under it.
Called by tools/bake_ps1_pack.gd with `-- catalog`, or by hand: python3 godot/tools/ps1_catalog.py"""
import json
import os
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
CFG = json.load(open(os.path.join(ROOT, "godot", "data", "ps1_pack.json"), encoding="utf-8"))["PS1"]["textures"]
CELL, PAD, LABEL, COLS = 256, 12, 34, 4
BG, FG = (38, 34, 27), (232, 223, 200)  # PANEL_DARK and TEXT_PAPER of the palette

try:
    font = ImageFont.truetype("DejaVuSans.ttf", 15)
except OSError:
    font = ImageFont.load_default(15)

names = list(CFG)
rows = (len(names) + COLS - 1) // COLS
img = Image.new("RGB", (PAD + COLS * (CELL + PAD), PAD + rows * (CELL + LABEL + PAD)), BG)
draw = ImageDraw.Draw(img)
for k, name in enumerate(names):
    tex = Image.open(os.path.join(ROOT, "godot", "materials", "ps1", "tex", name + ".png")).convert("RGB")
    n = tex.width
    tiled = Image.new("RGB", (n * 2, n * 2))
    for ty in range(2):
        for tx in range(2):
            tiled.paste(tex, (tx * n, ty * n))
    x = PAD + (k % COLS) * (CELL + PAD)
    y = PAD + (k // COLS) * (CELL + LABEL + PAD)
    img.paste(tiled.resize((CELL, CELL), Image.NEAREST), (x, y))
    draw.text((x, y + CELL + 3), name, font=font, fill=FG)
    draw.text((x, y + CELL + 19), "%d px, %s m per tile" % (n, CFG[name]["metres"]), font=font, fill=FG)
out = os.path.join(ROOT, "docs", "img", "ps1_pack.png")
os.makedirs(os.path.dirname(out), exist_ok=True)
img.save(out, optimize=True)
print("catalog:", out)
