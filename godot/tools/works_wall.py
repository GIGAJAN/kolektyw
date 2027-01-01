#!/usr/bin/env python3
"""One outer wall of a depot 6 works building, from data to proof, in one command (#1175).

  python godot/tools/works_wall.py kotlarnia S              bake, import, index, pictures, tests
  python godot/tools/works_wall.py kotlarnia S --no-bake    the same without the bake (3-4 min), e.g. after a change in the game's scripts
  python godot/tools/works_wall.py halaWoz W@57             a side with more walls: its key as in works_looks.json
  python godot/tools/works_wall.py kotlarnia S --out DIR    where the pictures go (default: a new temporary folder)

Before: the wall's side stands in data/depot6/works_looks.json and its shape in shells.json "skins" (the bake prints that line);
without them the game still shows the grey wall, so this stops and says what is missing.
Pictures: far (night), sun (the same with a light the game does not have), near (flashlight), in (from inside, looking for gaps).
The exit code is 1 when a step fails. Whether the wall looks right is for a person to say.
"""
import argparse
import json
import os
import subprocess
import sys
import tempfile
from pathlib import Path

from depot_works_shapes import find, set_name    # the same reading of a key as the bake

ROOT = Path(__file__).resolve().parents[2]
DATA = ROOT / "godot/data/depot6"
LAVAPIPE = "/opt/lavapipe/lvp_icd.json"          # the cloud's drawing by processor; a person's computer has its own driver
TESTS = ["depot6_layout", "depot6_works", "depot6_foundry", "depot6_shapes", "depot6_character", "depot6_index", "depot6_walks", "wall_slits"]
OUTWARD = {"N": (0, 1, 0), "S": (0, -1, 180), "E": (1, 0, 90), "W": (-1, 0, -90)}  # x, z, the yaw that looks at the wall


def load(name):
    return json.loads((DATA / f"{name}.json").read_text(encoding="utf-8"))


def cameras(wall, far, low):
    """low = where the shape begins: over a lower house you look from its roof."""
    dx, dz, yaw = OUTWARD[wall["side"]]
    mid, c = sum(wall["a"]) / 2, wall["c"]

    def cam(name, off, along, turn, pitch, torch):
        x, z = (c + dx * off, mid + along) if dx else (mid + along, c + dz * off)
        return f"{name},{x:.2f},{1.7 if name == 'in' else low + 1.7:g},{z:.2f},{yaw + turn},{pitch},{torch}"
    up = [0, 0, 0] if low else [11, 14, 35]
    return [cam("far", far, 0, 0, up[0], 0), cam("sun", far, 0, 0, up[1], "0,sun"), cam("near", 2.6, 2.3, 0, up[2], 1), cam("in", -8, 0, 180, 22, 0)]


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("building")
    p.add_argument("side", help="N, E, S, W = the longest wall on that side; else its key, as in works_looks.json")
    p.add_argument("--no-bake", action="store_true")
    p.add_argument("--out")
    p.add_argument("--far", type=float, default=22, help="metres from the wall to the far camera; less where a house stands in the way")
    p.add_argument("--godot", default=os.environ.get("GODOT", "godot"))
    a = p.parse_args()
    walls = [w for b in load("works")["BUILDINGS"] if b["id"] == a.building for w in b["walls"]]
    try:
        wall = find(walls, a.side)
    except (AssertionError, AttributeError) as e:
        sys.exit(f"{a.side} does not name one wall of {a.building} in works.json: {e}")
    name = set_name(a.building, a.side)
    env = dict(os.environ)
    if "VK_ICD_FILENAMES" not in env and os.path.exists(LAVAPIPE):
        env["VK_ICD_FILENAMES"] = LAVAPIPE

    def run(*cmd, check=True):
        print("+", *cmd, flush=True)
        if subprocess.run([str(x) for x in cmd], cwd=ROOT, env=env).returncode and check:
            sys.exit(f"FAILED: {cmd[0]} {cmd[1]}")

    if not a.no_bake:
        run(sys.executable, "godot/tools/bake_depot_props.py", "-", name)
    pieces = load("shells")["skins"].get(a.building, {}).get("pieces", [])
    if a.side not in load("works_looks").get(a.building, {}).get("walls", {}) or not any(q["set"] == name for q in pieces):
        sys.exit("The wall is not in the game yet: put its side in works_looks.json and the bake's line in shells.json, then run again.")
    run(a.godot, "--headless", "--path", "godot", "--import")
    run(a.godot, "--headless", "--path", "godot", "-s", "res://tools/depot6_index.gd")
    out = Path(a.out or tempfile.mkdtemp(prefix="works_wall_")).resolve()
    out.mkdir(parents=True, exist_ok=True)
    pre = out / name[len("works_"):]
    shots = [Path(f"{pre}_{n}.png") for n in ("far", "sun", "near", "in")]
    for q in shots:
        q.unlink(missing_ok=True)
    # The pictures first, alone: drawn by the processor they would starve the tests' clocks. depot6_shots.gd kills itself at the end
    # (its exit code says nothing), so the new files are the check.
    run(sys.executable, "godot/tools/quiet.py", "-s", "res://tools/depot6_shots.gd", "--resolution", "960x640", "--", pre, *cameras(wall, a.far, load("works_looks")[a.building]["walls"][a.side].get("from", 0)), check=False)
    missing = [q.name for q in shots if not q.exists()]
    if missing:
        sys.exit(f"FAILED: no picture {missing}")
    run(sys.executable, "godot/test/run_tests.py", *TESTS)
    print(f"DONE. Look at: {pre}_far.png, _sun.png, _near.png, _in.png")


if __name__ == "__main__":
    main()
