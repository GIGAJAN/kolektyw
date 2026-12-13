"""Composes docs/img/ps1_pack.png: every PS1 pack texture tiled 2x2, scaled up with nearest, its name under it.
With the argument `wear` it composes docs/img/ps1_pack_wear.png instead: one row group per texture with light | base | heavy.
Called by tools/bake_ps1_pack.gd with `-- catalog`, or by hand: python3 godot/tools/ps1_catalog.py [wear]"""
import json
import os
import sys
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
PACK = json.load(open(os.path.join(ROOT, "godot", "data", "ps1_pack.json"), encoding="utf-8"))["PS1"]
CFG = PACK["textures"]
CELL, PAD, LABEL, COLS = 256, 12, 34, 4
BG, FG = (38, 34, 27), (232, 223, 200)  # PANEL_DARK and TEXT_PAPER of the palette

try:
    font = ImageFont.truetype("DejaVuSans.ttf", 15)
except OSError:
    font = ImageFont.load_default(15)

WEAR = len(sys.argv) > 1 and sys.argv[1] == "wear"
TEX = os.path.join(ROOT, "godot", "materials", "ps1", "tex")
if WEAR:
    # Three cells per texture (the texture once, scaled by a whole number so the pixels stay square), two textures per row.
    names = [n for n in CFG if os.path.exists(os.path.join(TEX, n + "_light.png"))]
    CELL, GROUPS = 256, 2
    levels = PACK["wearLevels"]
    gw = 3 * (CELL + PAD)
    rows = (len(names) + GROUPS - 1) // GROUPS
    img = Image.new("RGB", (PAD + GROUPS * (gw + PAD), PAD + rows * (CELL + LABEL + PAD)), BG)
    draw = ImageDraw.Draw(img)
    for k, name in enumerate(names):
        gx = PAD + (k % GROUPS) * (gw + PAD)
        y = PAD + (k // GROUPS) * (CELL + LABEL + PAD)
        for j, (suffix, label) in enumerate((("_light", "light"), ("", "base"), ("_heavy", "heavy"))):
            tex = Image.open(os.path.join(TEX, name + suffix + ".png")).convert("RGB")
            x = gx + j * (CELL + PAD)
            img.paste(tex.resize((CELL, CELL), Image.NEAREST), (x, y))
            wear = CFG[name].get("wear", {}).get(label, levels.get(label, 1.0))
            draw.text((x, y + CELL + 3), name + suffix, font=font, fill=FG)
            draw.text((x, y + CELL + 19), "wear %s" % wear, font=font, fill=FG)
    out = os.path.join(ROOT, "docs", "img", "ps1_pack_wear.png")
    img.save(out, optimize=True)
    print("catalog:", out)
    sys.exit(0)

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
