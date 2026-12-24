#!/usr/bin/env python3
"""Two folders of tools/night_views.gd (before, after) -> one Markdown table and side-by-side pictures (#1083).

  python godot/tools/night_table.py <before folder> <after folder> [<folder for the pictures> [view_on,view_on...]]

Prints every view as before -> after. A view is UNREADABLE when over 85 % of the picture is black AND the thing stands out less than
1.5 : 1. The pictures (1280x720 each half, before | after) are written for the views named, or for all.
"""
import json
import os
import sys


def load(folder):
    with open(os.path.join(folder, "numbers.json"), encoding="utf-8") as f:
        return json.load(f)


def bad(d):
    return d["black"] > 85 and d["contrast"] < 1.5


def main():
    if len(sys.argv) < 3:
        sys.exit(__doc__)
    a, b = load(sys.argv[1]), load(sys.argv[2])

    def pair(k, key, form):
        x, y = form % a[k][key], form % b[k][key]
        return x if x == y else "%s → **%s**" % (x, y)

    print("| View, torch | Black % | Black at your feet % | Median % | 95th % | Thing / around % | Contrast | Colour | Draws | Lights | Verdict before → after |")
    print("|---|---|---|---|---|---|---|---|---|---|---|")
    for k in a:
        if k not in b:
            continue
        verdict = " → ".join("**UNREADABLE**" if bad(d[k]) else "ok" for d in (a, b))
        print("| `%s` | %s | %s | %s | %s | %s / %s | %s | %s | %s | %s | %s |" % (
            k, pair(k, "black", "%.0f"), pair(k, "feet", "%.0f"), pair(k, "median", "%.1f"), pair(k, "p95", "%.0f"),
            pair(k, "thing", "%.1f"), pair(k, "around", "%.1f"), pair(k, "contrast", "%.2f"), pair(k, "colour", "%.1f"),
            pair(k, "draws", "%d"), pair(k, "lights", "%d"), verdict))
    if len(sys.argv) > 3:
        from PIL import Image
        os.makedirs(sys.argv[3], exist_ok=True)
        for k in sys.argv[4].split(",") if len(sys.argv) > 4 else a:
            left, right = (Image.open(os.path.join(p, k + ".png")).convert("RGB") for p in sys.argv[1:3])
            sheet = Image.new("RGB", (left.width + right.width + 8, left.height), (90, 90, 90))
            sheet.paste(left, (0, 0))
            sheet.paste(right, (left.width + 8, 0))
            sheet.save(os.path.join(sys.argv[3], "night_%s.png" % k), optimize=True)


if __name__ == "__main__":
    main()
