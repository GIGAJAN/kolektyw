#!/usr/bin/env python3
"""Bakes the farm's two cowsheds and the workshop (#856, part of #853) in the accepted sample's look.

  python godot/tools/bake_pgr_farm.py [name ...]      (needs Pillow + numpy; no name = all, about 12 min on four cores)
      names: a_out a_in b_out b_in floor floorb shop shopfloor (pictures), roofs timber stalls ruin shop_set inner junk (pieces), build (puts the buildings together)
  godot --headless --path godot --import
  godot --headless --path godot -s res://tools/build_pgr_farm.gd

Sizes and places: data/pgr/buildings.json. Painters: pgr_wall.py (outside of the cowsheds, the sample's own), pgr_farm_paint.py (all other whole surfaces),
pgr_farm_sets.py (pieces), pgr_farm_shells.py (how they stand). Sources and rules: as bake_pgr_sample.py (palette colours, at most 512 px and 24 colours a sheet).
Out: materials/pgr/farm_*.png + .tres, data/pgr/farm_<set>.json + .bin (pieces), data/pgr/solids.json (colliders); `build` also leaves the finished
shapes in <temp>/pgr_farm for build_pgr_farm.gd, which packs them into places/pgr/farm_*.scn.
"""
import json, os, sys, tempfile, time
sys.dont_write_bytecode = True
from multiprocessing import Pool
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import bake_pgr_sample as base                                          # noqa: E402
import cellar_props_kit as kit                                          # noqa: E402
from bake_cellar_props import save_meshes, save_png                     # noqa: E402
import pgr_farm_paint as paint, pgr_farm_sets as sets, pgr_farm_shells as shells, pgr_wall   # noqa: E402
from pgr_farm_shells import Skin                                        # noqa: E402

DATA, MATS, TEMP = base.DATA, base.MATS, os.path.join(tempfile.gettempdir(), "pgr_farm")
NOTE = "The farm's real buildings (#856). Written by tools/bake_pgr_farm.py, never by hand."
CFG = json.load(open(os.path.join(DATA, "buildings.json"), encoding="utf8"))
SMP = json.load(open(os.path.join(DATA, "sample.json"), encoding="utf8"))["wall"]
SHED = CFG["shed"]
W, H, SILL = SHED["window"]
kit.Photos, kit.to_palette = base.Repo, base.few_colours
shells.SAMPLE_HOLES[:] = [(o["x"] - o["w"] / 2, o["x"] + o["w"] / 2, o["y"], o["y"] + o["h"]) for o in SMP["windows"] if o["kind"] != "brick"] + [(SMP["gate"]["x0"], SMP["gate"]["x1"], 0.0, SMP["gate"]["h"])]
BASE = {"cowshed_a": {"S": 0.0, "N": 63.0, "W": 126.0, "E": 147.0}, "cowshed_b": {"S": 210.0, "N": 273.0, "W": 336.0, "E": 357.0}}   # every wall its own stretch of the noise

# ---------------------------------------------------------------- which wall lies on which sheet
half, deep, t = SHED["len"] / 2, SHED["deep"] / 2, SHED["thick"]
OUT = {"cowshed_a": Skin("farm_a_out", 80, 3.2, {"S": [(-half, -6.4), (6.4, half)], "N": [(-half, half)], "W": [(-deep, deep)], "E": [(-deep, deep)]}),
       "cowshed_b": Skin("farm_b_out", 80, 3.2, {"S": [(-half, half)], "N": [(-half, half)], "W": [(-deep, deep)], "E": [(-deep, deep)]})}
IN = {k: Skin("farm_%s_in" % k[-1], 53, 3.2, {"S": [(-half, half)], "N": [(-half, half)], "W": [(-deep, deep)], "E": [(-deep, deep)]}) for k in OUT}
SH = CFG["workshop"]
SHOP = {(k, i): Skin("farm_shop_%s_%s" % ("ends" if k in "SN" else k.lower(), "in" if i else "out"), 46 if k in "SN" else 56, SH["ridge"] if k in "SN" else SH["wall"],
                     {"S": [(-5, 5)], "N": [(-5, 5)]} if k in "SN" else {k: [(-9, 9)]}) for k in "SNEW" for i in (0, 1)}
FW, FP = (SHED["len"] - 2 * t) / 4, 45.0
FLOOR = {"w": FW, "u": round(FW * FP) / 512, "v": round((SHED["deep"] - 2 * t) * FP) / 512}
SFW, SFH, SFP = SH["len"] - 2 * SH["thick"], (SH["deep"] - 2 * SH["thick"]) / 2, 54.0
SHOPFLOOR = {"h": SFH, "u": round(SFW * SFP) / 512, "v": round(SFH * SFP) / 512}
LIFT = {"junk": 1.35, "timber": 1.38, "roofs": 1.22, "ruin": 1.30, "stalls": 1.22}          # what is only ever seen in torch light is painted lighter
SETS = {"roofs": sets.roofs, "timber": sets.timber, "stalls": sets.stalls, "ruin": sets.ruin, "shop_set": sets.shop, "inner": sets.inner, "junk": sets.junk}


def patches(name, key, wall):
    """What this wall was mended with: every walled-up window, and by the seed a new patch every few metres, never two of a size."""
    r, h2 = np.random.default_rng(CFG[name]["seed"] * 10 + ord(key)), half if key in "SN" else deep
    red, blocks, render = [], [], []
    for i, (u, kind, _) in enumerate(wall["windows"]):
        if kind in ("brick", "block"):
            b = [u - W / 2 - r.uniform(0.0, 0.15), SILL - r.choice([0.0, 0.0, 1.36]) - 0.02, u + W / 2 + r.uniform(0.0, 0.15), SILL + H + 0.02]
            (red if kind == "brick" else blocks).append(b)
    gates = wall.get("gates", [])
    u = -h2 + r.uniform(0.2, 2.0)
    while u < h2 - 0.6:
        w = r.uniform(0.55, 1.75)
        kind = r.choice(["red", "red", "block", "render", "eave", "none"])
        if not any(g[0] - 0.35 < u + w and u < g[1] + 0.35 for g in gates):
            low = r.choice([0.36, 0.36, r.uniform(0.6, 1.2)])
            top = min(low + r.uniform(0.6, 1.3), SILL - 0.09)
            if kind == "red":
                red.append([u, low, u + w, top])
            elif kind == "block":
                blocks.append([u, 0.36, u + max(w, 0.9), min(0.36 + 0.2 * r.integers(3, 7), SILL - 0.09)])
            elif kind == "render":
                render.append([u, r.uniform(0.36, 1.3), u + w * 1.3, r.uniform(1.7, 3.1)])
            elif kind == "eave":
                red.append([u, r.uniform(2.55, 2.75), u + w, 3.2])
        u += w + r.uniform(0.9, 3.6)
    for g in gates:                                                          # gate jambs are always mended
        s = r.choice([-1, 1])
        red.append([g[0] - r.uniform(0.35, 0.6), 0.36, g[0], g[2]] if s < 0 else [g[1], 0.36, g[1] + r.uniform(0.35, 0.6), g[2]])
    return red, blocks, render


def outside(name, key, u0, px):
    """One strip of the outside of a cowshed: the sample's own painter, fed with this wall."""
    w, b = CFG[name]["walls"][key], BASE[name][key]
    r, h2 = np.random.default_rng(CFG[name]["seed"] * 7 + ord(key)), half if key in "SN" else deep
    red, blocks, render = patches(name, key, w)
    sh = lambda q: [[a + b, c, d + b, e] for a, c, d, e in q]
    if name == "cowshed_a" and key == "S":                                     # what runs on from the sample's edges
        render.append([-7.3, 0.36, -5.9, 1.3])
        red.append([5.75, 2.35, 7.15, 3.2])
    if name[-1] == "a" and key == "S":
        red, blocks, render = ([q for q in k if q[2] < -6.4 or q[0] > 6.35 or q[0] in (5.75, -7.3)] for k in (red, blocks, render))
    cracks = []
    for i, (u, kind, _) in enumerate(w["windows"]):
        s = r.choice([-1, 1])
        if r.random() < 0.55:
            up = r.random() < 0.4
            cracks.append(((u + b + s * W / 2, 2.45 if up else 1.66), (u + b + s * (W / 2 + r.uniform(0.1, 0.8)), 3.2 if up else r.uniform(0.36, 0.9)), r.uniform(0.009, 0.013)))
    gates = [dict(x0=g[0] + b, x1=g[1] + b, h=g[2], lintel=0.26) for g in w.get("gates", []) if g[2] < 5]
    dry = sorted({x for s, row, x in CFG[name]["roof"]["missing"] if s == key and row == 0})
    wet = [(-half - 0.3 + (i + 0.5) * SHED["step"]) * (1 if key == "S" else -1) + b for i in dry]
    for s, x0, x1, row in CFG[name]["roof"]["holes"]:
        if s == key and row == 0:
            wet += [q * (1 if key == "S" else -1) + b for q in np.arange(max(x0, -half) + 0.8, min(x1, half), 2.3) + r.uniform(-0.5, 0.5)]
    wall = dict(x0=u0 + b, h=3.2, px=px, plinth=SMP["plinth"], windows=[dict(x=u + b, w=W, y=SILL, h=H, kind=k) for u, k, _ in w["windows"]], gates=gates, red=sh(red), blocks=sh(blocks), render=sh(render), wet=wet,
                muck=[(g[0] + g[1]) / 2 + b for g in w.get("gates", [])] or [b - 999.0], ends=(b - h2 + 0.1, b + h2 - 0.1), cracks=cracks,
                holes=[[u + b, y, u + b + 0.3, y + 0.21] for u, y in zip(r.uniform(-h2, h2, 5), r.uniform(0.9, 2.9, 5))],
                spalls=[(g["x0"] + r.uniform(0.3, 2.0), g["h"] + 0.07, r.uniform(0.2, 0.45), 0.08) for g in gates])
    return pgr_wall.wall(dict(seed=854, wall=wall, roof=None))[0]


def leaks(name):
    """Where the sky shows: [(x, z, radius)] on the floor, a spot for every sheet that is gone."""
    n = int(round((SHED["len"] + 0.6) / SHED["step"]))
    big = CFG[name]["roof"]["holes"] if name[-1] == "b" else []
    return [(-half - 0.3 + (i + 0.5) * SHED["step"], (0.4 - (j + 0.5) * 1.55) if s == "S" else (-12.4 + (j + 0.5) * 1.55), 0.75 + 0.1 * (i % 4)) for s, j, i in sorted(shells.gone_sheets(CFG[name], SHED, n))
            if not any(q[0] == s and q[1] < -half - 0.3 + (i + 0.5) * SHED["step"] < q[2] for q in big)]


def inside(name, key, u0, px):
    c, w = CFG[name], CFG[name]["walls"][key]
    v = lambda u: -u                                                         # seen from inside, left and right change places
    windows = [(v(u), W / 2, SILL) for u, k, _ in w["windows"] if k not in ("brick", "block")]
    if name == "cowshed_a" and key == "S":
        windows += [(v((a + b) / 2), W / 2, y) for a, b, y, _ in shells.SAMPLE_HOLES[:-1]]
    gates = [(v(g[1]), v(g[0]), g[2]) for g in w.get("gates", [])]
    numbers, wet = [], []
    if key in "SN":
        i = 1 if key == "S" else 41
        for q0, q1 in shells.runs(c, key):
            m = int((q1 - q0) / SHED["pitch"])
            for k in range(m):
                x = q0 + (k + 0.5) * (q1 - q0) / m
                if i % 2 or key == "N":
                    numbers.append((-x if key == "S" else x, i))
                i += 1
        wet = [((-x if key == "S" else x), 0.35) for x, z, _ in leaks(name) if (z > -3.2 if key == "S" else z < -8.8)][::2]
    return paint.lime(u0, 512 / IN[name].ppm, 3.2, IN[name].ppm, c["seed"] + ord(key), windows, numbers, wet, gates, 0.0 if name[-1] == "a" else 0.55)[:, :px]


def shop_wall(key, i, u0):
    s, sk = 1 if i == 0 else -1, SHOP[key, i]
    windows = [(s * u, w / 2, y, y + h) for k, u, w, y, h in SH["windows"] if k == key]
    gates = [(min(s * a, s * b), max(s * a, s * b), h) for k, (a, b), h in (("S", SH["door"]["u"], SH["door"]["h"]), ("E", SH["side"]["u"], SH["side"]["h"])) if k == key]
    words = {("S", 0): [("МАСТЕРСКАЯ", -3.6, 4.25, 0.30)], ("W", 1): [("НЕ КУРИТЬ", 2.6, 2.75, 0.17)], ("N", 1): [("ЗАПЧАСТИ", 0.6, 2.9, 0.15)]}.get((key, i), [])
    wet = [s * (-(-SH["deep"] - 0.25 + (q[2] + 0.5) * 1.086) - 9) for q in SH["roof"]["missing"] if q[0] == key]
    return paint.plastered(u0, 512 / sk.ppm, sk.high, sk.ppm, SH["seed"] + 10 * ord(key) + i, bool(i), windows, gates, SH["ridge"] if key in "SN" else None, words, wet)


def sheet(skin, i, painter):
    a = np.zeros((512, 512, 3))
    a[:] = kit.PAL["SOOT"]
    for (wall, u0), (s, row) in skin.where.items():
        if s == i:
            p = painter(wall, u0)
            a[row * skin.px:row * skin.px + p.shape[0], :min(p.shape[1], 512)] = p[:, :512]
    return a


def job(j):
    """One picture or one set of pieces."""
    kind, name, i = j
    t0 = time.time()
    if kind == "set":
        base._now = {"ruin": "roof", "inner": "inner"}.get(name, "yard")
        s = kit.Set(CFG["cowshed_a"]["seed"] + len(name))
        SETS[name](s, CFG)
        img, meshes, high = kit.bake(s, [], "-", 512, LIFT.get(name, 1.10), place=False)
        assert img.shape[0] <= 512, "%s does not fit its picture (%d)" % (name, high)
        stem = "farm_" + name
        save_png(img, os.path.join(MATS, stem + ".png"))
        for layer in {l for _, l in meshes}:
            material(stem + ("" if layer == "solid" else "_cut"), stem, layer == "cut")
        save_meshes(meshes, os.path.join(DATA, stem), "Written by tools/bake_pgr_farm.py, never by hand (#856).")
        note = "filled to %d" % high
    else:
        pick = "wall"
        if kind == "out":
            a, stem = sheet(OUT[name], i, lambda w, u: outside(name, w, u, 512)), "%s_%d" % (OUT[name].stem, i)
        elif kind == "in":
            a, stem, pick = sheet(IN[name], i, lambda w, u: inside(name, w, u, 512)), "%s_%d" % (IN[name].stem, i), "ends"
        elif kind == "shop":
            a, stem, pick = sheet(SHOP[name], i, lambda w, u: shop_wall(w, name[1], u)), "%s_%d" % (SHOP[name].stem, i), "plaster"
        elif kind == "floor":
            c = CFG[name]
            rows = {k: shells.runs(c, k) for k in "SN"}
            a0, b0 = SHED["passage"]
            dark = [(q0, q1, *sorted((e, e + sg * SHED["trough"]))) for k, sg, e in (("S", 1, b0), ("N", -1, a0)) for q0, q1 in rows[k]]
            dark += [(c["rubble"]["x"][0], c["rubble"]["x"][1], c["rubble"]["z"][0], c["rubble"]["z"][1])]
            p = paint.shed_floor(-half + t + i * FW, FW, -SHED["deep"] + t, -t, FP, c["seed"], SHED, rows, leaks(name), dark, None if name[-1] == "a" else 0.5)
            a, stem, pick = pad(p), "%s_%d" % ("farm_floor" if name[-1] == "a" else "farm_floorb", i), "floor"
        else:
            pz, bn = SH["pit"]["z"], SH["bench"]
            dark = [(-4.7, bn["x"] + 0.35, *bn["z"])] + [(x - 0.2, x + 0.2, z - 0.9, z + 0.9) for x, z, _ in SH["shelves"]] + [(x - 0.25, x + 0.25, z - 0.25, z + 0.25) for x, z, _ in SH["drums"]] + [(2.0, 4.1, -7.7, -6.9)]
            p = paint.shop_floor(-SFW / 2, SFW, -SH["deep"] + SH["thick"] + i * SFH, -SH["deep"] + SH["thick"] + (i + 1) * SFH, SFP, SH["seed"], pz, dark,
                                 [(2.0, -SH["deep"] - 0.25 + (q[2] + 0.5) * 1.086) for q in SH["roof"]["missing"]])
            a, stem, pick = pad(p), "farm_shopfloor_%d" % i, "floor"
        base._now = pick
        img = base.picture(a, stem)
        material(stem, stem)
        note = ""
    print("FARM OK: %s %dx%d px, %d colours, %.0f s %s" % (stem, img.shape[1], img.shape[0], len(np.unique(img[..., :3].reshape(-1, 3), axis=0)), time.time() - t0, note), flush=True)


base.NEVER.update(plaster=[k for k in base.FRESH if not k.startswith("OIL_GREEN")] + base.REDS, floor=base.FRESH)
base.NEVER["inner"] = base.NEVER.get("yard", [])
base.MUST["inner"] = base.MUST.get("yard", []) + ["GLASS_DIRTY", "ETERNIT"]                 # the office panes and the pale concrete keep their colours beside the oil (#1050)
base.MUST.update(plaster="BRICK_DARK BRICK_SOOT BRICK_DULL".split())


def pad(p):
    return np.pad(p, ((0, 512 - p.shape[0]), (0, 512 - p.shape[1]), (0, 0)), "edge")


def material(stem, tex, cut=False):
    m = '[gd_resource type="StandardMaterial3D" format=3]\n\n[ext_resource type="Texture2D" path="res://materials/pgr/%s.png" id="1_t"]\n\n; %s\n[resource]\n' % (tex, NOTE)
    m += "transparency = 2\nalpha_scissor_threshold = 0.4\ncull_mode = 2\n" if cut else ""
    m += 'vertex_color_use_as_albedo = true\nalbedo_texture = ExtResource("1_t")\nroughness = 0.9\nmetallic_specular = 0.2\ntexture_filter = 2\ntexture_repeat = false\n'
    with open(os.path.join(MATS, stem + ".tres"), "w", encoding="utf8", newline="\n") as f:
        f.write(m)


def pieces():
    """The baked sets back from data/pgr."""
    out = {}
    for name in SETS:
        info = json.load(open(os.path.join(DATA, "farm_%s.json" % name), encoding="utf8"))["meshes"]
        blob = open(os.path.join(DATA, "farm_%s.bin" % name), "rb").read()
        got = {}
        for m in info:
            q = np.frombuffer(blob, np.dtype([("p", "<i2", 3), ("n", "i1", 4), ("t", "<u2", 2)]), m["vertices"], m["at"])
            i = np.frombuffer(blob, "<u4", m["corners"], m["at"] + m["vertices"] * 14)
            P, N, T = q["p"] * 0.0005, q["n"][:, :3] / 127.0, q["t"] / 65535.0
            got[m["piece"], m["layer"]] = [(P[k], N[k], T[k]) for k in i]
        out["farm_" + name] = got
    return out


def build():
    P = shells.Parts(pieces())
    os.makedirs(TEMP, exist_ok=True)
    solids = {}
    for name in ("cowshed_a", "cowshed_b", "workshop"):
        c = CFG[name]
        out = shells.Out(c["seed"], 15.0 if name != "workshop" else 99.0)
        if name == "workshop":
            shells.workshop(out, P, c, {k: SHOP[k, 0] for k in "SNEW"}, {k: SHOP[k, 1] for k in "SNEW"}, SHOPFLOOR)
        else:
            shells.cowshed(out, P, c, SHED, name[-1], OUT[name], IN[name], dict(FLOOR, stem="farm_floor" if name[-1] == "a" else "farm_floorb"), IN["cowshed_b"])
            if c["weeds"]:
                shells.weeds(out, c, SHED, 0.5)
        blob, info, tris = b"", [], 0
        for (mat, chunk), parts in sorted(out.m.items()):
            v = np.vstack(parts)
            q = np.zeros(len(v), dtype=[("p", "<f4", 3), ("n", "i1", 3), ("c", "u1"), ("t", "<f4", 2)])
            q["p"], q["n"], q["c"], q["t"] = np.round(v[:, :3], 4), np.round(v[:, 3:6] * 127), np.round(v[:, 8] * 255), np.round(v[:, 6:8], 5)
            u, inv = np.unique(q, return_inverse=True)
            info.append(dict(material=mat, chunk=int(chunk), at=len(blob), vertices=len(u), corners=len(inv)))
            blob += u.tobytes() + inv.astype("<u4").tobytes()
            tris += len(inv) // 3
        with open(os.path.join(TEMP, name + ".bin"), "wb") as f:
            f.write(blob)
        json.dump(info, open(os.path.join(TEMP, name + ".json"), "w"))
        solids[name] = out.solids
        print("FARM OK: %s, %d meshes, %d triangles, %d colliders" % (name, len(info), tris, len(out.solids)))
    with open(os.path.join(DATA, "solids.json"), "w", encoding="utf8", newline="\n") as f:
        f.write('{"_comment": "What stops you in the farm\'s buildings (#856), in each building\'s own frame (buildings.json). c = centre, s = size, r = degrees; hull = corners; out = it stands outside the walls. Written by tools/bake_pgr_farm.py build, never by hand."')
        for k, v in solids.items():
            f.write(',\n"%s": [\n%s\n]' % (k, ",\n".join(" " + json.dumps(q, separators=(",", ":")) for q in v)))
        f.write("}\n")
    print("shapes in", TEMP)


def main():
    jobs = [("out", k, i) for k in OUT for i in range(OUT[k].count)] + [("in", k, i) for k in IN for i in range(IN[k].count)]
    jobs += [("floor", k, i) for k in ("cowshed_a", "cowshed_b") for i in range(4)] + [("shopfloor", "", i) for i in (0, 1)]
    jobs += [("shop", k, i) for k in SHOP if k[0] != "N" for i in range(SHOP[k].count)] + [("set", k, 0) for k in SETS]
    label = lambda j: dict(out="%s_out" % str(j[1])[-1:], floor="floor" if j[1] == "cowshed_a" else "floorb", set=j[1], **{"in": "%s_in" % str(j[1])[-1:]}).get(j[0], j[0])
    want = sys.argv[1:]
    todo = [j for j in jobs if not want or label(j) in want or "%s_%d" % (label(j), j[2]) in want]
    if todo:
        with Pool(min(4, len(todo))) as p:
            p.map(job, todo, 1)
    if not want or "build" in want:
        build()


if __name__ == "__main__":
    main()
