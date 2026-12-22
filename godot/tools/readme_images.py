#!/usr/bin/env python3
"""Pictures of the repo's front page (#749): takes them in the game, then writes docs/img/readme/.

  python godot/tools/readme_images.py                 all pictures (about 10 minutes without a graphics card)
  python godot/tools/readme_images.py cellar radio    only these
  python godot/tools/readme_images.py --raw <folder>  keep the raw PNGs there; ones already in it are not taken again

Needs Pillow (pip install pillow). Godot runs through quiet.py: nothing shows on the screen. It gets its own empty
save folder, so nobody's save is touched. For every picture: <name>.webp (1280x720, exactly as the game drew it) and
thumb/<name>.webp (640x360, the README shows it smaller). The banner is the title screen of the game in a very wide window.
The plates under it (label_*.png) are drawn here, without Godot.
"""
import argparse
import os
import random
import re
import subprocess
import sys
import tempfile

from PIL import Image

TOOLS = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(os.path.dirname(os.path.dirname(TOOLS)), "docs", "img", "readme")
THUMB = (640, 360)
# The same small lift for every thumbnail: night pictures turn to black when they are this small. The full pictures are untouched.
THUMB_GAMMA = 0.8

# name -> (tool, its arguments; {out} = the PNG, {dir} = an empty folder, for tools that name the file themselves), [file in {dir}]
SHOTS = {
    "banner": ("menu_shot.gd", "title {out} state=saved"),
    "gatehouse": ("depot6_lamp_shots.gd", "shots={dir}/x only=gate_5m", "x_gate_5m.png"),
    "guard": ("readme_guard_shot.gd", "{out}"),
    "bag": ("bag_shot.gd", "{out} power_cable_copper,motor_winding,old_radio,circuit_board,extension_cord,medal,wristwatch"),
    "cellar": ("shot.gd", "cellar {out} 60 3.0 0 0.6 82 -4"),
    "corridor": ("shot.gd", "cellar {out} 60 4.7 0 5.2 0 -3"),
    "strip": ("strip_shot.gd", "{dir} power_cable_copper 1.0 good", "good.png"),
    "map": ("shot.gd", "cellar {out} 60 open=map:depot clock=1290"),
    "radio": ("radio_bed_shot.gd", "{out} radio on=1"),
    "protocol": ("shot.gd", "cellar {out} 60 raid=read"),
    "scrapyard": ("scrapyard_shot.gd", "{out} own=copper_burnt:12.5,steel:30,aluminium:6 money=340 focus=copper_burnt days=4"),
    "lombard": ("lombard_shot.gd", "{out} own=medal:2,wristwatch:1,silver_spoons:1 money=340 focus=wristwatch"),
    "garage": ("garage_shot.gd", "{out} money=2600 focus=lada"),
    "elevator": ("elevator_shot.gd", "{out} stage=2 own=copper_burnt:30,copper_bright:20 put=copper_burnt:25,copper_bright:15"),
}

# Two small tin plates under the banner, lettered with the game's own typewriter font: file name -> (words, plate, rim), palette colours.
LABELS = {
    "label_download": ("Download for Windows", "5a3a26", "b8662e"),
    "label_godot": ("Made in Godot 4.8", "26221b", "5a4632"),
}
INK = "e8dfc8"


def rgb(code: str) -> tuple:
    return tuple(int(code[i:i + 2], 16) for i in (0, 2, 4))


def label(name: str) -> None:
    """A plate with chipped edges, drawn in the font's own pixels and enlarged three times without smoothing."""
    words, plate, rim = LABELS[name]
    godot = os.path.dirname(TOOLS)
    with open(os.path.join(godot, "scripts", "pixel_font.gd"), encoding="utf-8") as f:
        code = f.read()
    letters = code[code.index("const ORDER"):code.index("const COLUMNS")]
    order = "".join(re.findall(r'"((?:[^"\\]|\\.)*)"', letters)).replace('\\"', '"').replace("\\\\", "\\")
    sheet = Image.open(os.path.join(godot, "materials", "ui", "typewriter_body.png")).convert("LA")
    size = (len(words) * 9 + 18, 25)
    im = Image.new("RGBA", size, rgb(plate) + (255,))
    rnd = random.Random(name)
    for x in range(size[0]):
        for y in range(size[1]):
            edge = min(x, y, size[0] - 1 - x, size[1] - 1 - y)
            if edge == 0 and rnd.random() < 0.3:
                im.putpixel((x, y), (0, 0, 0, 0))
            elif edge < 2 and rnd.random() < 0.8:
                im.putpixel((x, y), rgb(rim) + (255,))
    for i, letter in enumerate(words):
        at = order.index(letter)
        cell = sheet.crop((at % 16 * 10, at // 16 * 19, at % 16 * 10 + 10, at // 16 * 19 + 19))
        im.paste(rgb(INK) + (255,), (9 + i * 9, 3), cell.getchannel("A"))
    im.resize((size[0] * 3, size[1] * 3), Image.Resampling.NEAREST).save(os.path.join(OUT, name + ".png"), optimize=True)


def take(name: str, raw: str) -> str:
    out = os.path.join(raw, name + ".png")
    if os.path.exists(out):
        return out
    tool, args, *made = SHOTS[name]
    folder = tempfile.mkdtemp(prefix="readme_")
    env = dict(os.environ, APPDATA=folder, XDG_DATA_HOME=folder)
    argv = [a.format(out=out, dir=folder) for a in args.split(" ")]
    size = "2560x840" if name == "banner" else "1280x720"
    subprocess.run([sys.executable, os.path.join(TOOLS, "quiet.py"), "--resolution", size,
                    "-s", "res://tools/" + tool, "--", *argv], env=env, check=False)
    if made:
        os.replace(os.path.join(folder, made[0]), out)
    if not os.path.exists(out):
        sys.exit(f"{name}: {tool} saved no picture")
    return out


def write(name: str, png: str) -> None:
    im = Image.open(png).convert("RGB")
    im.save(os.path.join(OUT, name + ".webp"), quality=84, method=6)
    if name != "banner":
        lift = [round(255 * (i / 255) ** THUMB_GAMMA) for i in range(256)] * 3
        small = im.resize(THUMB, Image.Resampling.BOX).point(lift)
        small.save(os.path.join(OUT, "thumb", name + ".webp"), quality=84, method=6)


def main() -> None:
    p = argparse.ArgumentParser()
    p.add_argument("names", nargs="*")
    p.add_argument("--raw", default="")
    a = p.parse_args()
    raw = os.path.abspath(a.raw or tempfile.mkdtemp(prefix="readme_raw_"))
    os.makedirs(raw, exist_ok=True)
    os.makedirs(os.path.join(OUT, "thumb"), exist_ok=True)
    for name in LABELS:
        label(name)
    for name in a.names or SHOTS:
        write(name, take(name, raw))
        print("README IMAGE", name, flush=True)


if __name__ == "__main__":
    main()
