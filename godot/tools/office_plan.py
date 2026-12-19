#!/usr/bin/env python3
"""Top-down plan of the office (biuro), one panel per floor, from the JSON of tools/office_dump.gd (#618).
   python3 godot/tools/office_plan.py dump.json out.png
Dark = walls (shell, partitions), white gaps = doors, blue = windows on that floor (orange = the window crosses the floor slab),
brown = stairs, green line = lamperia faces (red = not on a wall), grey boxes = furniture, text = room ids."""
import json, sys
from PIL import Image, ImageDraw, ImageFont

S = 24.0                       # px per metre
X0, X1, Z0, Z1 = -97.0, -62.5, 139.5, 154.0
FLOOR_Y = [(0.0, 3.1), (3.3, 3.1), (6.6, 3.15)]
d = json.load(open(sys.argv[1]))
W, H = int((X1 - X0) * S), int((Z1 - Z0) * S)
try:  # a font with Polish letters; the PIL default has none
    font = ImageFont.truetype("DejaVuSans.ttf", 11)
except OSError:
    font = ImageFont.load_default()

def px(x, z):  # +z up on the page (north up)
    return ((x - X0) * S, (Z1 - z) * S)

def rect(dr, x0, x1, z0, z1, fill=None, outline=None, width=1):
    a = px(x0, z1); b = px(x1, z0)
    dr.rectangle([a[0], a[1], b[0], b[1]], fill=fill, outline=outline, width=width)

def shell_rect(s):  # the wall band of an outer segment (T = 0.4 inward)
    T = 0.4
    if s["axis"] == "x":
        c0, c1 = (s["c"], s["c"] + T) if s["side"] == "S" else (s["c"] - T, s["c"])
        return s["a0"], s["a1"], c0, c1
    c0, c1 = (s["c"], s["c"] + T) if s["side"] == "W" else (s["c"] - T, s["c"])
    return c0, c1, s["a0"], s["a1"]

panels = []
for fi, (fy, fh) in enumerate(FLOOR_Y):
    im = Image.new("RGB", (W, H + 22), (245, 243, 236))
    dr = ImageDraw.Draw(im)
    dr.text((6, 4), "floor %d  (y %.1f)" % (fi, fy), fill=(0, 0, 0), font=font)
    ov = Image.new("RGB", (W, H), (245, 243, 236)); od = ImageDraw.Draw(ov)
    for r in d["rooms"]:
        x0, x1, z0, z1 = r["rect"]
        col = (214, 200, 170) if r["floor"] == "boards" else (170, 175, 180)
        rect(od, x0, x1, z0, z1, fill=col)
    for p in d["props"]:
        if p["floor"] == fi:
            x0, x1, z0, z1 = p["rect"]; rect(od, x0, x1, z0, z1, fill=(150, 150, 150))
    for s in d["solids"]:
        x0, x1, z0, z1, y0, y1 = s["rect"]
        if y1 > fy and y0 < fy + fh:
            rect(od, x0, x1, z0, z1, fill=(140, 90, 50))
    for p in d["partitions"]:
        if p["floor"] != fi: continue
        x0, x1, z0, z1, y0, y1 = p["rect"]
        rect(od, x0, x1, z0, z1, fill=(40, 40, 40))
        for g in p["gaps"]:
            if p["axis"] == "x": rect(od, g[0], g[1], z0 - 0.01, z1 + 0.01, fill=(255, 255, 255))
            else: rect(od, x0 - 0.01, x1 + 0.01, g[0], g[1], fill=(255, 255, 255))
    for s in d["shell"]:
        x0, x1, z0, z1 = shell_rect(s)
        rect(od, x0, x1, z0, z1, fill=(90, 60, 60))
        for o in s["ops"]:
            if fi == 0:
                if s["axis"] == "x": rect(od, o["a"], o["b"], z0 - 0.01, z1 + 0.01, fill=(255, 255, 255))
                else: rect(od, x0 - 0.01, x1 + 0.01, o["a"], o["b"], fill=(255, 255, 255))
        for w in s["wins"]:
            lo, hi = max(w["y0"], fy), min(w["y1"], fy + fh)
            if hi <= lo: continue
            crosses = w["y0"] < fy + fh < w["y1"] or w["y0"] < fy < w["y1"] or (w["y0"] < fy + fh + 0.2 and w["y1"] > fy + fh + 0.05)
            col = (255, 150, 30) if (w["y0"] < fy + fh + 0.2 and w["y1"] > fy + fh + 0.05) or (w["y0"] < fy - 0.05 and w["y1"] > fy) else (40, 120, 255)
            if s["axis"] == "x": rect(od, w["a0"], w["a1"], z0 - 0.02, z1 + 0.02, fill=col)
            else: rect(od, x0 - 0.02, x1 + 0.02, w["a0"], w["a1"], fill=col)
    for f in d["faces"]:
        if f["zone"] != "biuro" or not (abs(f["y"] - fy) < 0.05): continue
        c = f["c"] + f["side"] * 0.01
        col = (0, 170, 0) if f.get("ok", True) else (230, 0, 0)
        if f["axis"] == "x":
            a = px(f["a0"], c); b = px(f["a1"], c)
        else:
            a = px(c, f["a0"]); b = px(c, f["a1"])
        od.line([a, b], fill=col, width=2)
    for r in d["rooms"]:
        x0, x1, z0, z1 = r["rect"]
        name = r.get("names", {}).get(str(fi), "")
        a = px((x0 + x1) / 2 - 0.12 * (len(name) + 3), (z0 + z1) / 2 + 0.6)
        od.text(a, r["id"] + " " + name, fill=(0, 0, 0), font=font)
    im.paste(ov, (0, 22))
    panels.append(im)
out = Image.new("RGB", (W, (H + 22) * 3), (255, 255, 255))
for i, p in enumerate(panels):
    out.paste(p, (0, i * (H + 22)))
out.save(sys.argv[2])
print("saved", sys.argv[2], out.size)
