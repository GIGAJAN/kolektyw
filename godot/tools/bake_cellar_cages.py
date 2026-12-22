#!/usr/bin/env python3
"""Paints the storage cages' wood (#659): godot/materials/cellar/cage_wood.png, one picture for every board front,
partition and door, each with its OWN area (nothing is shared, so nothing can repeat).

  python godot/tools/bake_cellar_cages.py <photo folder> [<preview.png>]        (needs Pillow + numpy)
Reads the boards from data/cellar/layout.json ("cage_wood"), the same lists tools/cage_wood.gd builds the mesh from.

<photo folder>/cc0/ : Poly Haven, licence CC0, 1K colour maps, https://polyhaven.com/a/<name> : rough_wood, medieval_wood,
  old_planks_02, wood_planks_dirt, weathered_planks (grain, knots, splits), rusty_metal_sheet (tin and hardware).
  Only their light and dark is used; the colours are the game palette.
Look reference (nothing copied from it): our own photo osiedle-04-koszary-szopy.jpg in the private moodboard repo, a row
of storage sheds: nearly black boards, bleached grey low down, pale splinters, small hand-painted numbers.
RAW PHOTOS NEVER GO INTO THIS PUBLIC REPO.
"""
import json, os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import numpy as np                                             # noqa: E402
from PIL import Image, ImageDraw                               # noqa: E402
import bake_cellar_wall as cw                                  # noqa: E402
from bake_cellar_wall import PAL, blur, detail, load, lum, mix, noise, shift, ss  # noqa: E402
import bake_cellar_rooms as rooms                              # noqa: E402

OUT = os.path.join(HERE, "..", "materials", "cellar", "cage_wood.png")
LAYOUT = os.path.join(HERE, "..", "data", "cellar", "layout.json")
USE = ("WOOD WOOD_DARK FLOORBOARDS LOCUST_POD ROBINIA_BARK CINDER SOOT TAR COAL MUD DIRT MORTAR_DARK MORTAR_GREY FENCE_GREY "
       "SILICATE_DARK SILICATE CONCRETE_DARK WHITEWASH_DARK WHITEWASH_LIGHT VARNISH RUST RUST_BRIGHT WOOL_DARK").split()
# Every board was found somewhere else: what it is made of, by tone. First the common ones, last the odd one.
TONES = [["DIRT", "SILICATE_DARK", "FENCE_GREY", "WOOD", "CONCRETE_DARK", "DIRT", "LOCUST_POD"],      # grey, dry
         ["WOOD", "LOCUST_POD", "DIRT", "CINDER", "WOOD", "MORTAR_DARK"],                            # brown, greasy
         ["CINDER", "WOOD_DARK", "MORTAR_DARK", "LOCUST_POD", "SOOT", "CONCRETE_DARK"],              # wet, nearly black
         ["WOOD_DARK", "CINDER", "FLOORBOARDS", "LOCUST_POD", "MORTAR_DARK"]]                        # leftovers (partitions)
rooms.LETTERS["№"] = [[(0, 0), (0, 1.4), (.55, 0), (.55, 1.4)], [(.85, .9), (.7, .7), (.85, .5), (1.0, .7), (.85, .9)], [(.7, .3), (1.0, .3)]]
rooms.LETTERS["/"] = [[(.1, -.1), (.8, 1.5)]]


class Wood:
    def __init__(self, root):
        self.src = []
        for name, metres, turn in (("rough_wood", 1.3, 0), ("medieval_wood", 1.5, 0), ("old_planks_02", 1.6, 0),
                                   ("wood_planks_dirt", 1.5, 0), ("weathered_planks", 1.9, 0)):
            d = detail(lum(load(root, "cc0/%s.jpg" % name)), 60)
            self.src.append((np.clip(d / max(d.std(), 1e-3) * 0.17, -0.55, 0.45), metres))
        rust = load(root, "cc0/rusty_metal_sheet.jpg")
        self.rust = ss(0.02, 0.22, rust[..., 0] - rust[..., 2])
        self.tin = detail(lum(rust), 40)

    def grain(self, r, along, across):
        """Grain for one board; along/across = metres on the board (pictures of any shape)."""
        d, m = self.src[r.integers(len(self.src))]
        k = d.shape[0] / m
        iy = (along * k + r.integers(0, 9999)).astype(int) % d.shape[0]
        ix = ((across * k * (1 if r.random() < 0.5 else -1)) + r.integers(0, 9999)).astype(int) % d.shape[1]
        return d[iy, ix]

    def sheet(self, field, u0, y0):
        k = 1024 / 1.5
        return field[((cw.YY + y0) * k).astype(int) % field.shape[0], ((cw.UU + u0) * k).astype(int) % field.shape[1]]


def points(b):
    return list(zip(b[2::2], b[3::2]))


def shape(p, grow=0.0):
    im = Image.new("L", (cw.W * cw.S, cw.H * cw.S), 0)
    q = [(u * cw.PPM, (cw.HIGH_M - y) * cw.PPM) for u, y in p]
    d = ImageDraw.Draw(im)
    d.polygon(q, fill=255)
    if grow:
        d.line(q + [q[0], q[1]], fill=255, width=int(grow * 2 * cw.PPM), joint="curve")
    return np.asarray(im) > 127


def one_board(col, wood, r, p, tone, bright):
    """One board: its own timber, grain, knots, splits and worn edges."""
    us, ys = [q[0] for q in p], [q[1] for q in p]
    flat = max(us) - min(us) > max(ys) - min(ys)
    m = shape(p, 0.012)
    along, across = (cw.UU, cw.YY) if flat else (cw.YY, cw.UU)
    a0, a1 = (min(us), max(us)) if flat else (min(ys), max(ys))
    c0, c1 = (min(ys), max(ys)) if flat else (min(us), max(us))
    bow = 0.012 * np.sin(along * r.uniform(1.0, 2.6) + r.uniform(0, 6))
    g = wood.grain(r, along, across + bow)
    band = noise(*((0.5, 0.011) if flat else (0.011, 0.5)), 2) - 0.5          # year rings, long streaks
    cloud = noise(*((0.5, 0.12) if flat else (0.12, 0.5)), 2)
    names = TONES[tone]
    c = np.broadcast_to(PAL[names[r.integers(len(names))]], cw.UU.shape + (3,)).copy()
    c = mix(c, names[r.integers(len(names))], ss(0.42, 0.66, cloud) * 0.8)
    f = 1 + 1.1 * g + 0.75 * band
    for _ in range(r.integers(0, 4)):                                         # knots push the grain aside
        ka, kc, kr = r.uniform(a0, a1), r.uniform(c0 + 0.015, c1 - 0.015), r.uniform(0.010, 0.019)
        d = np.hypot((along - ka) / 1.7, across + bow - kc) / kr
        f = f + 0.22 * np.cos(d * 2.6) * np.exp(-d / 2.2) - 0.75 * ss(1.0, 0.7, d)
    c = c * (np.clip(f, 0.22, 1.9) * bright)[..., None]
    for _ in range(r.integers(1, 4)):                                         # splits run in from the ends
        end, sgn = (a0, 1) if r.random() < 0.5 else (a1, -1)
        ln, kc = r.uniform(0.12, 0.7), r.uniform(c0 + 0.015, c1 - 0.015)
        t = (along - end) * sgn / ln
        wob = kc + 0.010 * np.sin(along * r.uniform(5, 9) + r.uniform(0, 6)) + bow
        c = mix(c, "COAL", ss(1.0, 0.5, np.abs(across - wob) / (0.0085 * np.clip(1.15 - t, 0.3, 1))) * (t < 1) * 0.85)
    for _ in range(r.integers(1, 5)):                                         # splinters torn off: fresh pale wood
        ka, kc, ln = r.uniform(a0, a1), r.choice([c0, c1, r.uniform(c0, c1)]), r.uniform(0.03, 0.16)
        d = np.abs(along - ka) / ln + np.abs(across - kc) / r.uniform(0.007, 0.016)
        c = mix(c, ("VARNISH", "WOOL_DARK", "FENCE_GREY", "SILICATE")[r.integers(4)], ss(1.05, 0.8, d + 0.6 * band) * 0.75)
    near = np.minimum(across - c0, c1 - across)                               # sawn edges: one catches light, one is dirt
    c = mix(c, "TAR", ss(0.012, 0.004, across - c0 if r.random() < 0.7 else near) * 0.55)
    c = mix(c, "SILICATE", ss(0.014, 0.004, c1 - across) * ss(0.45, 0.7, noise(0.10, 0.10, 2)) * 0.4)
    ends = np.minimum(along - a0, a1 - along) + 0.05 * (cloud - 0.5)
    c = c * (1 - 0.35 * ss(0.07, 0.0, ends))[..., None]
    col[m] = c[m]
    return col


def runs_below(col, u, y, ln, wd, colour, t0, r):
    """Something ran down from (u, y): thin, wandering, stronger at the top."""
    t = (y - cw.YY) / ln
    wob = u + 0.012 * np.sin(cw.YY * r.uniform(6, 14) + r.uniform(0, 6))
    s = ss(1.0, 0.45, np.abs(cw.UU - wob) / (wd * (1.35 - 0.7 * np.clip(t, 0, 1)))) * (t > 0) * ss(1, 0.25, t + 0.5 * (noise(0.03, 0.12, 2) - 0.5))
    return mix(col, colour, s * t0)


def nails(b, rail_ys, r):
    """Where the board crosses a rail: one or two nails, never in line."""
    p = points(b)
    us, ys = [q[0] for q in p], [q[1] for q in p]
    if max(us) - min(us) > max(ys) - min(ys):
        return [(u + r.normal(0, 0.008), r.uniform(min(ys) + 0.015, max(ys) - 0.015)) for u in rail_ys if min(us) < u < max(us)]
    out = []
    for y in rail_ys:
        if min(ys) + 0.05 < y < max(ys) - 0.05:
            for k in ((0.25, 0.75) if r.random() < 0.7 else (0.5,)):
                out.append((min(us) + (max(us) - min(us)) * k + r.normal(0, 0.008), y + r.normal(0, 0.016)))
    return out


def metal(col, wood, m, r, tin=False):
    """Hardware (strap, hasp) or a patch of roofing tin: rust with a little steel left, dark lower edge."""
    rust = wood.sheet(wood.rust, r.uniform(0, 9), r.uniform(0, 9))
    c = np.broadcast_to(PAL["CONCRETE_DARK" if tin else "SOOT"], cw.UU.shape + (3,)).copy()
    c = mix(c, "RUST", ss(0.15, 0.55, rust + 0.5 * (noise(0.07, 0.10, 3) - 0.4)))
    c = mix(c, "RUST_BRIGHT", ss(0.60, 0.72, noise(0.05, 0.07, 3) + 0.25 * rust) * 0.55)
    c = c * (1 + 1.3 * wood.sheet(wood.tin, 1.1, 0.3) + 0.25 * (noise(0.02, 0.02) - 0.5))[..., None]
    px = cw.S
    f = m.astype(float)
    c = mix(c, "FENCE_GREY", np.clip(f - shift(f, px, 0), 0, 1) * 0.45)
    c = mix(c, "COAL", np.clip(f - shift(f, -px, 0), 0, 1) * 0.7)
    col = mix(col, "COAL", np.clip(shift(f, int(px * 1.5), px // 2) - f, 0, 1) * 0.6)   # its shadow on the wood
    col[m] = c[m]
    return col


def panel(p, wood):
    w, h = p["pic"][2:]
    pt = p["paint"]
    cw.canvas(w, h, w / PPM, 6590 + pt["seed"])
    r = np.random.default_rng(100 + pt["seed"])
    col = rooms.flat("TAR")
    boards = p.get("boards", []) + p.get("beams", [])
    tone = pt.get("tone", 0)
    for i, b in enumerate(boards):
        odd = i in pt.get("odd", [])
        col = one_board(col, wood, r, points(b), 1 if odd and tone != 1 else tone, r.uniform(0.58, 0.98) * (1.25 if odd else 1))
    big, mid, fine = noise(0.7, 0.6, 3), noise(0.16, 0.16, 3), noise(0.028, 0.028, 2)
    down = noise(0.035, 0.7, 2)
    top = p.get("top", 2.3)

    # --- dust and cobweb grey high up, whitewash that dripped when the ceiling was done
    col = mix(col, "MORTAR_GREY", ss(0.45, 0.8, big) * ss(1.2, 2.2, cw.YY) * 0.28)
    for u, y in pt.get("splash", []):
        d = np.hypot(cw.UU - u, (cw.YY - y) * 0.8)
        blob = ss(0.66, 0.72, mid * 0.8 + 0.5 * ss(0.22, 0.0, d)) * (d < 0.3)
        for _ in range(9):
            q = r.normal(0, 0.11, 2)
            blob = np.maximum(blob, ss(1.0, 0.7, np.hypot(cw.UU - u - q[0], cw.YY - y - q[1]) / r.uniform(0.008, 0.026)))
        col = mix(col, "WHITEWASH_DARK", blob * ss(0.35, 0.6, 0.55 * down + 0.45 * fine) * 0.7)
        for _ in range(4):
            col = runs_below(col, u + r.normal(0, 0.09), y - r.uniform(0, 0.08), r.uniform(0.15, 0.6), 0.010, "WHITEWASH_DARK", 0.7, r)

    # --- water: rot climbs from the floor, board by board; a bleached band where it dries, white salt on its rim
    damp = pt["damp"]
    lift = np.zeros_like(cw.UU)
    for b in p.get("boards", []):
        lift[shape(points(b), 0.012)] = r.uniform(-0.35, 0.45)
    yy = (cw.YY + pt.get("floor", 0.0)) / (damp * (1 + lift + 0.7 * (down - 0.5) + 0.5 * (mid - 0.5)))
    col = mix(col, "SILICATE_DARK", ss(2.6, 1.3, yy) * ss(0.8, 1.2, yy) * ss(0.35, 0.65, down) * 0.5)
    col = mix(col, "ROBINIA_BARK", ss(1.25, 0.75, yy) * 0.7)
    col = mix(col, "COAL", ss(0.75, 0.25, yy + 0.4 * (fine - 0.5)) * 0.8)
    col = mix(col, "WHITEWASH_DARK", np.exp(-((yy - 1.2) / 0.09) ** 2) * ss(0.45, 0.65, mid) * 0.45)
    mould = ss(0.62, 0.72, noise(0.045, 0.06, 2) + 0.35 * pt.get("mould", 0.3) * ss(4.5, 0.8, yy))
    col = mix(col, "TAR", mould * 0.6 * ss(5.0, 1.5, yy))
    for _ in range(int(3 + 14 * pt.get("mould", 0.3))):                       # black runs from the ceiling joint
        col = runs_below(col, r.uniform(0, w / PPM), top - r.uniform(0, 0.1), r.uniform(0.4, 1.7), r.uniform(0.008, 0.022), "SOOT", r.uniform(0.4, 0.75), r)

    # --- people: a greasy shine at the lock, boot scuffs low on the door
    if "door" in p:
        a, _, b, _, hinge = p["door"]
        fu = (b - 0.05) if hinge == "l" else (a + 0.05)
        hy = pt.get("hand", 1.08)
        d = np.hypot((cw.UU - fu) / 0.17, (cw.YY - hy - 0.03) / 0.24) + 0.7 * (mid - 0.5)
        col = mix(col, "MUD", ss(1.15, 0.35, d) * 0.72)
        for _ in range(16):
            u, y, ln = r.uniform(a + 0.05, b - 0.05), abs(r.normal(0.2, 0.12)) + 0.06, r.uniform(0.02, 0.09)
            d = np.abs(cw.UU - u) / ln + np.abs(cw.YY - y - (cw.UU - u) * r.uniform(-0.5, 0.5)) / 0.011
            col = mix(col, ("FENCE_GREY", "COAL", "VARNISH")[r.integers(3)], ss(1.1, 0.7, d) * 0.6)

    # --- nails and what ran from them
    for b in p.get("boards", []):
        for u, y in nails(b, pt.get("nails", [0.45, 1.75, 2.17]), r):
            if r.random() < 0.75:
                col = runs_below(col, u, y, r.uniform(0.07, 0.42), r.uniform(0.007, 0.012), ("RUST", "SOOT", "RUST", "RUST_BRIGHT")[r.integers(4)], r.uniform(0.5, 0.9), r)
            d = np.hypot(cw.UU - u, cw.YY - y)
            col = mix(col, "RUST", ss(0.022, 0.010, d) * 0.6)
            col = mix(col, "COAL", (d < 0.0085).astype(float))

    # --- the number: a brush, oil paint, whoever had some; it sank into the wood and wore off with it
    if pt.get("text"):
        t = rooms.write(pt["text"], pt["at"][0], pt["at"][1], pt["size"], pt["width"], 40 + pt["seed"])
        hold = ss(0.36, 0.56, 0.5 * fine + 0.5 * down + 0.1)
        col = mix(col, "COAL", np.clip(shift(t, cw.S // 2, cw.S // 2) - t, 0, 1) * 0.35)
        col = mix(col, pt["colour"], t * hold * 0.8)
        n = len(pt["text"]) * 1.25 * pt["size"]
        for _ in range(pt.get("drips", 4)):
            col = runs_below(col, pt["at"][0] + r.uniform(0, n), pt["at"][1] + 0.01, r.uniform(0.05, 0.22), 0.008, pt["colour"], 0.75, r)

    # --- iron on top of it all, and its rust on the wood below
    for kind in ("sheets", "metal"):
        for b in p.get(kind, []):
            q = points(b)
            us, ys = [e[0] for e in q], [e[1] for e in q]
            for _ in range(2 + int((max(us) - min(us)) / 0.13)):
                col = runs_below(col, r.uniform(min(us), max(us)), min(ys) + 0.01, r.uniform(0.08, 0.5), r.uniform(0.007, 0.015), ("RUST", "RUST", "RUST_BRIGHT", "SOOT")[r.integers(4)], r.uniform(0.4, 0.8), r)
        for b in p.get(kind, []):
            q = points(b)
            col = metal(col, wood, shape(q), r, kind == "sheets")
            us, ys = [e[0] for e in q], [e[1] for e in q]
            if kind == "sheets":
                spots = [(u + r.normal(0, 0.012), y) for u in (min(us) + 0.02, max(us) - 0.02) for y in np.arange(min(ys) + 0.03, max(ys), 0.17)]
            else:
                spots = [(u, (min(ys) + max(ys)) / 2) for u in np.arange(min(us) + 0.05, max(us) - 0.03, 0.115)]
            for u, y in spots:
                d = np.hypot(cw.UU - u, cw.YY - y)
                col = mix(col, "COAL", ss(0.016, 0.010, d) * 0.9)
                col = mix(col, "SILICATE", (d < 0.007) * 0.7)
    out, _ = cw.finish(col, pt.get("lift", 1.0), USE)
    return out


def strip(i, wood):
    """Sawn timber lying along the picture: rails, posts, ledges."""
    cw.canvas(214, 10, 214 / PPM, 8800 + i)
    r = np.random.default_rng(i)
    col = one_board(rooms.flat("TAR"), wood, r, [(0, 0), (cw.LEN_M, 0), (cw.LEN_M, cw.HIGH_M), (0, cw.HIGH_M)], 3, 0.95)
    return cw.finish(col, 1.0, USE)[0]


def padlock(i, w, h):
    """Three old padlocks, bigger pixels per cm than the wood (the lock is 6 cm); the shackle is the top quarter."""
    cw.canvas(w, h, 0.12, 900 + i)
    u, y = cw.UU / cw.LEN_M, cw.YY / cw.HIGH_M
    c = rooms.flat(("CINDER", "SOOT", "CONCRETE_DARK")[i])
    n = noise(0.03, 0.03, 3)
    c = mix(c, "RUST", ss(0.46, 0.66, n + 0.25 * (0.5 - y)))
    c = mix(c, "RUST_BRIGHT", ss(0.62, 0.7, noise(0.02, 0.03, 2)) * 0.7)
    c = mix(c, "SILICATE", ss(0.05, 0.03, np.abs(u - 0.2)) * ss(0.4, 0.6, n) * 0.6)
    c = c * (0.75 + 0.6 * y)[..., None]
    key = np.hypot((u - 0.52) * 1.0, (y - 0.27) * 1.3)
    c = mix(c, "COAL", np.maximum(key < 0.07, (np.abs(u - 0.52) < 0.03) & (y < 0.27) & (y > 0.13)).astype(float))
    c = mix(c, "COAL", (np.abs(y - 0.585) < 0.02) * 0.8)
    return cw.finish(c, 1.0, USE)[0]


def main():
    global PPM
    conf = json.load(open(LAYOUT, encoding="utf8"))["cage_wood"]
    PPM = conf["px_per_m"]
    wood = Wood(sys.argv[1])
    aw, ah = conf["atlas"]
    atlas = np.zeros((ah, aw, 3), np.uint8) + (PAL["TAR"] * 255).astype(np.uint8)

    def place(x, y, a):
        g = np.pad(a, ((2, 2), (2, 2), (0, 0)), "edge")                       # a rim, so mipmaps never mix two pictures
        atlas[max(y - 2, 0):y - 2 + g.shape[0], max(x - 2, 0):x - 2 + g.shape[1]] = g[:, :aw - x + 2]
    for p in conf["panels"]:
        place(p["pic"][0], p["pic"][1], panel(p, wood))
    for i, (x, y) in enumerate(conf["strips"]):
        place(x, y, strip(i, wood))
    for i, (x, y, w, h) in enumerate(conf["locks"]):
        place(x, y, padlock(i, w, h))
    im = cw.save(atlas, OUT)
    if len(sys.argv) > 2:
        im.resize((im.width * 3, im.height * 3), Image.NEAREST).save(sys.argv[2])


if __name__ == "__main__":
    main()
