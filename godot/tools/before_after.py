#!/usr/bin/env python3
"""Pastes "before" and "after" photos of the same cameras side by side (#810).

  python godot/tools/before_after.py <before prefix or folder> <after prefix or folder> <out.png> [scale]

Cloud and PC alike (needs Pillow). Example, after two runs of tools/depot6_prop_shots.gd
with out=/tmp/shots/before and out=/tmp/shots/after:

  python godot/tools/before_after.py /tmp/shots/before /tmp/shots/after /tmp/shots/before_after.png

A prefix matches <prefix>_*.png and pictures pair up by what follows it (camera and mode).
A folder takes all its .png, paired by file name. Scale (default 0.5) shrinks the sheet.
"""
import glob
import os
import sys

from PIL import Image, ImageChops, ImageDraw, ImageFont


def pictures(where):
    if os.path.isdir(where):
        return {os.path.basename(p)[:-4]: p for p in glob.glob(os.path.join(glob.escape(where), "*.png"))}
    start = len(os.path.basename(where)) + 1
    return {os.path.basename(p)[start:-4]: p for p in glob.glob(glob.escape(where) + "_*.png")}


def main():
    if len(sys.argv) not in (4, 5):
        sys.exit(__doc__)
    before, after = pictures(sys.argv[1]), pictures(sys.argv[2])
    out = sys.argv[3]
    scale = float(sys.argv[4]) if len(sys.argv) == 5 else 0.5
    for name in sorted(set(before) ^ set(after)):
        print("UNMATCHED %s (only %s)" % (name, "before" if name in before else "after"))
    names = sorted(set(before) & set(after))
    if not names:
        sys.exit("no pictures with the same camera name")
    font = ImageFont.load_default(size=16)
    rows = []
    for name in names:
        pair = [Image.open(d[name]).convert("RGB") for d in (before, after)]
        if pair[0].size != pair[1].size:
            print("DIFF %s sizes differ %s %s" % (name, pair[0].size, pair[1].size))
        else:
            diff = ImageChops.difference(*pair)
            r, g, b = diff.split()
            worst = ImageChops.lighter(ImageChops.lighter(r, g), b)
            changed = sum(worst.histogram()[1:])
            print("DIFF %s changed pixels %.2f%% max %d" % (name, 100.0 * changed / (diff.width * diff.height), worst.getextrema()[1]))
        cells = []
        for img, word in zip(pair, ("przed", "po")):
            img = img.resize((round(img.width * scale), round(img.height * scale)))
            draw = ImageDraw.Draw(img)
            text = "%s  %s" % (word, name)
            draw.rectangle(draw.textbbox((6, 4), text, font=font), fill="black")
            draw.text((6, 4), text, font=font, fill="white")
            cells.append(img)
        row = Image.new("RGB", (cells[0].width + cells[1].width + 6, max(c.height for c in cells)), "white")
        row.paste(cells[0], (0, 0))
        row.paste(cells[1], (cells[0].width + 6, 0))
        rows.append(row)
    sheet = Image.new("RGB", (max(r.width for r in rows), sum(r.height + 6 for r in rows) - 6), "white")
    y = 0
    for row in rows:
        sheet.paste(row, (0, y))
        y += row.height + 6
    sheet.save(out)
    print("BEFORE_AFTER OK %d pairs -> %s" % (len(names), out))


if __name__ == "__main__":
    main()
