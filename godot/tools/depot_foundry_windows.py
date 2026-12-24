#!/usr/bin/env python3
"""The see-through windows of depot 6's foundry: what the game has to know about them, from the same Window definitions the baked
walls are made of (depot_foundry_shapes.py, depot_foundry_sides.py), and the painted glass taken out of the walls.

  python godot/tools/depot_foundry_windows.py            writes data/depot6/foundry_windows.json (no photos, no painting: seconds)
  python godot/tools/depot_foundry_windows.py clear      also takes the painted panes out of data/depot6/props_foundry*.bin

bake_depot_props.py does both by itself. `clear` gives an already baked wall what its next bake gives it, and leaves every other
triangle and the whole picture alone; on a wall that is clear already it changes nothing.
Only panes with paper or paint behind them ("p") stay in the shape: nobody sees through those.
"""
import json, os, sys
sys.dont_write_bytecode = True
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
DATA = os.path.join(HERE, "..", "data", "depot6")
GLASS = -0.17                                                      # = depot_foundry_shapes.GLASS
SETS = ("foundry", "foundry_west", "foundry_south", "foundry_east")


def papered(w):
    """The papered panes of a window: (u0, u1, y0, y1). The arch belongs to the top row."""
    cw, rh = (w.u1 - w.u0) / w.cols, (w.y1 - w.y0) / w.rows
    return [(w.u0 + i * cw, w.u0 + (i + 1) * cw, w.y1 - (j + 1) * rh, w.y1 - j * rh + (w.rise if j == 0 else 0.0))
            for j, row in enumerate(w.panes.split()) for i, kind in enumerate(row) if kind == "p"]


def clear(tris, windows, off):
    """tris = [(point, normal, uv), ...] of a finished piece, `off` already taken off its points. The two triangles of every painted
    pane quad go; its papered panes come back in their place, each with its own bit of the same picture."""
    lay = lambda v: abs(v[0][2] - GLASS) < 4e-4 and v[1][2] > 0.9
    out, k = [], 0
    while k < len(tris):
        t = tris[k:k + 6]
        w = None
        if len(t) == 6 and all(lay(v) for v in t):
            lo, hi = np.min([v[0] for v in t], 0) + off, np.max([v[0] for v in t], 0) + off
            w = next((q for q in windows if np.abs(np.array([lo[0] - q.u0, hi[0] - q.u1, lo[1] - q.y0, hi[1] - q.y1 - q.rise])).max() < 2e-3), None)
        if w is None:
            out += tris[k:k + 3]
            k += 3
            continue
        k += 6
        M = np.linalg.lstsq(np.array([[v[0][0], v[0][1], 1.0] for v in t]), np.array([v[2] for v in t]), rcond=None)[0]
        for a, b, c, d in papered(w):
            q = [np.array([u, y, GLASS]) - np.array([off[0], off[1], 0.0]) for u, y in ((a, d), (b, d), (b, c), (a, c))]     # clockwise from outside: Godot's front
            v = [(p, t[0][1], tuple(np.array([p[0], p[1], 1.0]) @ M)) for p in q]
            out += [v[0], v[1], v[2], v[0], v[2], v[3]]
    return out


def built():
    """The four sets as shapes only: [(set, the Foundry object), ...]."""
    import cellar_props_kit as kit
    import depot_foundry_paint as paint
    import depot_foundry_shapes as shapes
    import depot_foundry_sides as sides
    out = []
    for name, make in zip(SETS, (shapes.Foundry, sides.West, sides.South, sides.East)):
        f = make(kit.Set(0))
        f.build()
        for k in paint.BORROWED:
            kit.PAL.pop(k, None)
        out.append((name, f))
    return out


def write(sets=None):
    from depot_foundry_shapes import course
    n = lambda *v: [round(float(x), 4) for x in v]
    rows = []
    for _, f in sets or built():
        for _, p, w in f.glazed:
            m, cw, rh = w.cu, (w.u1 - w.u0) / w.cols, (w.y1 - w.y0) / w.rows
            dir = 1 if p.side in "NW" else -1
            rows.append({"name": w.name, "side": p.side, "c": p.c, "at": n(p.start + dir * m)[0], "dir": dir, "w": n(w.u1 - w.u0)[0], "y0": w.y0, "y1": w.y1, "rise": w.rise,
                         "cols": w.cols, "rows": w.rows, "panes": w.panes, "seed": w.seed, "arc": [n(u - m, y) for u, y in w.arc()],
                         "bars": [n(a - m, b - m, c, d) for a, b, c, d in w.bars], "hung": [n(w.u0 + cw * 0.5 - m, w.y0 + k * rh - 0.10, cw * 0.98, 0.044, -13) for k in w.lone],
                         "tin": [n(w.u0 + u - m, w.y0 + (w.rows - row) * rh + dy, a, b, tilt) for u, row, dy, a, b, tilt, _ in w.tin],
                         "fill": [n(w.u0 + a - m, w.u0 + b - m, course(y)) for a, b, y in w.fill or []]})
    text = ('{"_comment": "The see-through windows of the foundry, written by tools/depot_foundry_windows.py from the Window definitions of the baked walls, never by hand. '
            'side, c = the wall and its face, at = the window\'s middle along the wall, dir = which way u runs on the map (u = metres to the right of the middle, seen from outside), '
            'panes from the top row down: o whole, c cracked, g smashed, p papered, s sheet over it. arc = its top; bars [u0, u1, y0, y1]; hung = bars that hang [u, y, length, width, tilt]; '
            'tin = sheets [u, y of a corner, width, height, tilt]; fill = bricked up from below to [u0, u1, y].",\n "glass": %s, "windows": [\n' % -GLASS)
    with open(os.path.join(DATA, "foundry_windows.json"), "w", encoding="utf8", newline="\n") as f:
        f.write(text + ",\n".join("  " + json.dumps(r) for r in rows) + "\n]}\n")
    return len(rows)


def read(base):
    info = json.load(open(base + ".json", encoding="utf8"))
    blob = open(base + ".bin", "rb").read()
    kind = np.dtype([("p", "<i2", 3), ("n", "i1", 4), ("t", "<u2", 2)])
    out = {}
    for m in info["meshes"]:
        v = np.frombuffer(blob, kind, m["vertices"], m["at"])[np.frombuffer(blob, "<u4", m["corners"], m["at"] + m["vertices"] * kind.itemsize)]
        out[m["piece"], m["layer"]] = [(np.array(q["p"]) / 2000.0, np.array(q["n"][:3]) / 127.0, tuple(np.array(q["t"]) / 65535.0)) for q in v]
    return out, info["_comment"]


def main():
    sets = built()
    print("%d windows written" % write(sets))
    if sys.argv[1:] != ["clear"]:
        return
    from bake_cellar_props import save_meshes
    for name, f in sets:
        base = os.path.join(DATA, "props_" + name)
        meshes, comment = read(base)
        was = sum(len(v) for v in meshes.values()) // 3
        for (piece, layer), v in meshes.items():
            meshes[piece, layer] = clear(v, [w for q, _, w in f.glazed if q == piece], f.shift[piece])
        save_meshes(meshes, base, comment)
        print("%s: %d triangles, %d before" % (name, sum(len(v) for v in meshes.values()) // 3, was))


if __name__ == "__main__":
    main()
