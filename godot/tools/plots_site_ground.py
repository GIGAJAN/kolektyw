"""The mud of the whole allotment garden (#828): the sample's ground recipe (plots_ground.py), but for many paths, beds and puddles, and
cut into tiles of 512 px. Everything is painted by where it lies in the garden (never by tile), so no seam and no repeat shows.

Numbers: data/plots/site.json. The bumps are only seen; the floor the player walks on is flat.
"""
import numpy as np
from PIL import Image
from cellar_props_kit import A, mix, n3, ramp, resize, ss, turn
from plots_ground import PX, SS, marks, to_path


def bodies(cfg):
    """What stands on the ground: [x, z, half w, half d, ry] of everything with a collider."""
    out = []
    for t in cfg["things"]:
        b = t.get("body")
        if not b:
            continue
        B = turn(0, t.get("ry", 0), 0)
        o = B @ A(b.get("off", [0, 0])[0], 0, b.get("off", [0, 0])[1])
        half = [b["box"][0] / 2, b["box"][2] / 2] if "box" in b else [b["post"][0] * 0.8] * 2
        out.append((t["at"][0] + o[0], t["at"][1] + o[2], half[0], half[1], t.get("ry", 0) + b.get("ry", 0)))
    return out


def near(box, x0, z0, x1, z1, by=2.5):
    return x1 > box[0] - by and x0 < box[0] + box[2] + by and z1 > box[1] - by and z0 < box[1] + box[2] + by


def ways_on(more):
    """The ways on from the fork as far as they are seen: edge.more.arms, each with what lies past its end."""
    return [a + b for a, b in zip(more.get("arms", []), more.get("seen", [[]] * 9))]


def along(x, z, way):
    """Metres to the line, the same with a sign (one side of it, the other), metres along it."""
    pts, L = [np.array(p, float) for p in way], 0.0
    best, s, al = np.full(x.shape, 99.0), np.zeros_like(x), np.zeros_like(x)
    for a, b in zip(pts, pts[1:]):
        n = np.linalg.norm(b - a)
        t = (b - a) / n
        f = np.clip((x - a[0]) * t[0] + (z - a[1]) * t[1], 0, n)
        dx, dz = x - a[0] - t[0] * f, z - a[1] - t[1] * f
        d = np.hypot(dx, dz)
        k = d < best
        best, s, al, L = np.where(k, d, best), np.where(k, np.sign(dx * t[1] - dz * t[0]) * d, s), np.where(k, L + f, al), L + n
    return best, s, al, L


def wood_depth(x, z, cfg):
    """Metres into the wood from its edge (edge.line, and the road edge.more cuts out of it); below 0 on the open ground."""
    line = [np.array(p, float) for p in cfg["edge"]["line"]]
    d, inside = np.full(x.shape, 99.0), np.zeros(x.shape, bool)
    for a, b in zip(line, line[1:]):
        t = np.clip(((x - a[0]) * (b - a)[0] + (z - a[1]) * (b - a)[1]) / ((b - a) @ (b - a)), 0, 1)
        d = np.minimum(d, np.hypot(x - a[0] - t * (b - a)[0], z - a[1] - t * (b - a)[1]))
        if a[1] != b[1]:
            inside ^= ((a[1] > z) != (b[1] > z)) & (x < (b[0] - a[0]) * (z - a[1]) / (b[1] - a[1]) + a[0])
    d = np.where(inside, -d, d)
    more = cfg["edge"].get("more")
    if more:                                                   # as scripts/outdoor/wood_line.gd
        for way in [more["path"]] + ways_on(more):
            d = np.minimum(d, to_path(x, z, way)[0] - more["by"])
        for a, b, r in more.get("rooms", []):
            d = np.minimum(d, np.hypot(x - a, z - b) - r)
    return d


def before_more(cfg):
    """The same garden without the road that runs on into the wood (edge.more, road.more, its puddles): what was accepted before it is baked from this."""
    out = {**cfg, "edge": {k: v for k, v in cfg["edge"].items() if k != "more"}, "road": {k: v for k, v in cfg["road"].items() if k != "more"}}
    out["puddles"] = [p for p in cfg["puddles"] if not p.get("more")]
    return out


def road(x, z, cfg):
    """The old road and, where there is one, its way on into the wood: one set of masks, so the ruts of one run out of those of the other."""
    a = first_road(x, z, cfg)
    if "more" not in cfg["road"]:
        return a
    b = wood_road(x, z, cfg)
    if b is None:
        return a
    out = {k: np.maximum(a[k], b[k]) for k in a if k != "y"}
    low, high = np.minimum(np.minimum(a["y"], b["y"]), 0), np.maximum(np.maximum(a["y"], b["y"]), 0)
    out["y"] = low + high * ss(-0.02, 0.0, low)
    for k in ("mid", "verge"):                                 # grass of the one does not stand in the ruts of the other
        out[k] = np.maximum(a[k] * (1 - np.clip(1.4 * b["rut"], 0, 1)), b[k] * (1 - np.clip(1.4 * a["rut"], 0, 1)))
    return out


def wood_road(x, z, cfg):
    """The road inside the wood (edge.more, #1189): the same recipe on its own line, but narrower, wetter and never twice the same: at the places of
    road.more the ruts part round a puddle, somebody drove past on the verge, grass closes the middle. In the lay-by people turned beside the
    straight ruts; at the fork the ruts part into three ways, one still driven, the others given back to the grass more and more."""
    g, m, zero, more = cfg["road"], cfg["road"]["more"], np.zeros_like(x), cfg["edge"]["more"]
    way, rooms = more["path"], more["rooms"]
    q = np.array(way + [p for a in ways_on(more) for p in a])
    box = (x.min(), z.min(), max(x.max() - x.min(), z.max() - z.min()))
    if not near(box, q[:, 0].min() - 11, q[:, 1].min() - 1, q[:, 0].max() + 11, q[:, 1].max() + 8):
        return None
    _, s, al, far = along(x, z, way)
    A3 = np.stack([x, zero, z], -1)
    w = lambda seed, cell, o=2: n3(A3, cell, seed, o)
    hump = lambda at, wide: np.exp(-((al - at) / wide) ** 2)
    deep = wood_depth(x, z, cfg)
    open_ = 1 - ss(-0.5, 2.0, deep)
    on = ss(0.0, 3.5, al) * open_
    inner = ss(5.0, 11.0, al)                                  # from here the trees stand close on both sides
    wander, crumble = 0.60 * (w(401, 4.1) - 0.5), 0.24 * (w(402, 0.5) - 0.5)
    u = s + wander + crumble
    k, track = g["deep"][0] * (1 + m["deeper"] * inner), g["track"]
    wide, press = g["rut"] * (0.5 + 1.2 * w(403, 1.0)), 0.72 + 0.5 * w(404, 2.3)
    pair = lambda v, half: np.exp(-((np.abs(v) - half) / wide) ** 2)
    a, b, r0 = rooms[0]                                        # the lay-by
    bay = ss(r0 + 0.5, r0 - 1.5, np.hypot(x - a, z - b))
    a, b, r1 = rooms[1]                                        # the fork
    fork = ss(r1 + 0.5, r1 - 1.5, np.hypot(x - a, z - b))
    ends = ss(far - m["fork"] + 1.2, far - m["fork"] - 0.2, al)        # from there on each way has its own ruts
    part, apart = zero, zero                                   # the ruts part round a puddle
    for at, wd, by in m["split"]:
        part, apart = np.maximum(part, hump(at, wd)), apart + by * hump(at, wd)
    half = track / 2 + apart
    rut = np.maximum(pair(u, half) * press, pair(u, track / 2) * part * 0.55)        # the older pair goes on through the water
    for at, wd, by in m["aside"]:                              # further on one of them kept to the verge
        h = hump(at, wd)
        rut = np.maximum(rut, pair(u - by * ss(0.05, 0.6, h), track / 2) * ss(0.05, 0.3, h) * 0.85)
    mire = zero
    for at, wd in m["mire"]:                                   # a low place that never dries: everybody tried another line
        h = hump(at, wd)
        mire = np.maximum(mire, h)
        rut = np.maximum(rut, np.maximum(pair(u - 0.75, track / 2) * 0.8, pair(u + 0.55, track / 2) * 0.65) * ss(0.25, 0.6, h))
    rut = rut * ends * (1 - (1 - m["through"]) * bay)
    c = m["turn"]["r"]                                         # where they turned round, beside the straight ruts
    q = np.hypot((x - m["turn"]["at"][0]) * 1.08, z - m["turn"]["at"][1]) + 2.2 * (w(405, 3.6) - 0.5) + crumble
    rings = [np.exp(-((q - c - i * track) / wide) ** 2) * ss(0.34 + 0.06 * i, 0.54 + 0.06 * i, w(406 + i, 2.4)) for i in (0, 1)]
    q2 = np.hypot(x - m["turn"]["again"][0], (z - m["turn"]["again"][1]) * 1.15) + 1.8 * (w(419, 2.8) - 0.5) + crumble
    rings.append(np.exp(-((q2 - m["turn"]["again"][2]) / wide) ** 2) * ss(0.40, 0.58, w(420, 2.0)) * 0.85)       # no two carts turned on the same circle
    ring = np.maximum(np.maximum(rings[0], rings[1]), rings[2]) * 0.95 * bay
    churned = ss(c + track + 1.1, c + 0.7, q) * ss(c - 1.3, c - 0.5, q)   # the middle of the turning place is left to the grass
    brim = np.exp(-((np.abs(np.abs(u) - half) - 0.34) / 0.11) ** 2) * (0.3 + w(407, 0.6)) * ends
    mud = np.maximum(ss(1.25, 0.90, np.abs(u) - apart - 0.9 * mire + 0.7 * (w(408, 0.7) - 0.5)) * ends, churned * 0.95)
    dry = 0.55 + 0.0 * x
    for at, wd in m["grassy"]:
        dry = np.maximum(dry, 0.55 + 0.75 * hump(at, wd))
    grassy, patchy = np.clip(dry - part - mire, 0, 1), w(410, 1.9)
    between = lambda v: ss(track / 2 - wide * 0.6, track / 2 - wide * 1.6, np.abs(v) + 0.10 * (w(409, 0.25) - 0.5))
    mid = between(u) * ss(0.24, 0.40, patchy + 0.3 * (grassy - 0.5)) * grassy * ends * (1 - 0.9 * churned)
    mid = np.maximum(mid, ss(c - 0.7, c - 1.6, q) * ss(0.30, 0.48, w(411, 1.5)))
    side = 0.5 + 0.5 * np.sign(s)                              # the ditch: on one side, broken, later on the other
    dug = lambda v: np.exp(-((np.abs(v + 0.8 * (w(412, 3.0) - 0.5)) - g["ditch"][0] - 0.1) / g["ditch"][1]) ** 2) * (0.5 + 0.5 * ss(0.35, 0.55, w(413, 2.1)))
    ditch = dug(s) * ss(4.0, 7.0, al) * np.clip(side * (ss(17.0, 14.0, al) + ss(46.0, 49.0, al)) + (1 - side) * ss(13.0, 16.5, al) * ss(52.0, 48.0, al), 0, 1) * (1 - bay) * (1 - fork)
    tongue, tufts = 1.1 * (w(415, 1.3) - 0.5), ss(0.26, 0.44, w(416, 2.2))
    verge = ss(half + 0.05, half + 0.45, np.abs(u) + tongue) * ss(4.0, 2.9, np.abs(u)) * tufts * (1 - churned) * (1 - 0.8 * mire) * ends
    tread = (np.sin(al * 2 * np.pi / 0.16 + np.abs(np.abs(u) - half) * 26) > 0.1) * ss(0.44, 0.54, w(418, 1.1)) * ends
    rut, mud = np.maximum(rut, ring), np.maximum(mud, 0.55 * fork * ss(5.0, 1.5, np.hypot(x - a, z - b) + 3.0 * (w(421, 1.6) - 0.5)))

    # the ways on: each begins in the last straight ruts and bends out of them
    i = np.searchsorted(np.cumsum([np.hypot(*(np.subtract(p, o))) for o, p in zip(way, way[1:])]), far - m["fork"])
    start, mid_ = np.array(way[i], float), np.array(way[-1], float)
    for n, (arm, (kept, grass, over)) in enumerate(zip(ways_on(more), m["arms"])):
        to = np.array(arm[2], float)
        bend = [(1 - f) ** 2 * start + 2 * f * (1 - f) * mid_ + f ** 2 * to for f in np.linspace(0, 1, 9)]
        _, s2, al2, _ = along(x, z, [start - (mid_ - start) * 0.2] + bend + arm[3:])
        v = s2 + wander + crumble
        worn = kept * ss(0.0, 1.6, al2) * (1 if kept > 0.9 else ss(0.60 - 0.5 * kept, 0.72 - 0.5 * kept, w(422 + n, 2.6) + 0.25 * kept))   # a way given up shows only here and there
        mine = pair(v, track / 2) * press * worn
        rut = np.maximum(rut, mine)
        mud = np.maximum(mud, ss(1.20, 0.85, np.abs(v) + 0.7 * (w(408, 0.7) - 0.5)) * kept ** 1.5 * ss(0.0, 1.6, al2))
        mid = np.maximum(mid, between(v) * ss(0.52 - 0.3 * grass, 0.66 - 0.3 * grass, patchy) * grass * ss(3.0, 5.5, al2))
        verge = np.maximum(verge, ss(track / 2 + 0.45 - 0.7 * over, track / 2 + 0.85 - 0.7 * over, np.abs(v) + tongue) * ss(4.4, 3.3, np.abs(v)) * ss(0.50 - 0.3 * over, 0.64 - 0.3 * over, w(416, 2.2)) * ss(4.0, 7.0, al2))
        ditch = np.maximum(ditch, dug(s2) * (s2 * (1 if n == 1 else -1) > 0) * ss(8.0, 11.0, al2) * 0.9)
        tread = np.maximum(tread, (np.sin(al2 * 2 * np.pi / 0.16 + np.abs(np.abs(v) - track / 2) * 26) > 0.1) * ss(0.44, 0.54, w(418, 1.1)) * ss(2.0, 3.0, al2) * (kept > 0.9))
    # the wide places are no empty plates: the wood comes in from their rims in tongues of old growth
    reach = m["rims"] * np.maximum(bay, fork)
    rim = ss(0.0, 1.2, deep + reach + 3.4 * (w(426, 2.3) - 0.5)) * (reach > 0.1) * ss(0.20, 0.36, w(427, 1.2))
    free = 1 - np.clip(1.4 * rut, 0, 1)
    rut = np.clip(rut, 0, 1) * on
    mud = mud * (1 - 0.85 * rim * free) * on
    mid, verge, ditch = mid * free * on, np.maximum(verge, rim) * free * (1 - 0.7 * mud) * on, ditch * (1 - rut) * on
    brim = brim * on * (1 - rut)
    hole = zero
    for h in m["holes"]:
        hole = np.maximum(hole, ss(1.15, 0.5, np.hypot((x - h[0]) / h[2], (z - h[1]) / h[3]) + 0.8 * (w(417, 0.4) - 0.5)))
    tread = tread * ss(0.55, 0.85, rut)
    y = -k * rut + 0.026 * brim - g["deep"][1] * ditch - k * hole * (1 - 0.5 * rut) + 0.022 * mid - 0.02 * mire * on
    return {"y": y, "rut": rut, "mid": mid, "mud": mud, "hole": hole * on, "ditch": ditch, "tread": tread, "verge": verge, "close": inner * open_}


def litter(x, z, cfg):
    """Where the floor of the wood is painted and not just black, 0-1: along the road in the wood and round the places of road.more.floor."""
    m = cfg["road"].get("more")
    if not m:
        return np.zeros_like(x)
    more = cfg["edge"]["more"]
    d = np.min([to_path(x, z, way)[0] for way in [more["path"]] + ways_on(more)], 0) - more["by"]
    for a, b, r in more["rooms"]:
        d = np.minimum(d, np.hypot(x - a, z - b) - r)
    out = ss(9.0, 5.0, d)
    for a, b, r in m["floor"]:
        out = np.maximum(out, ss(r, r * 0.6, np.hypot(x - a, z - b)))
    return out * ss(41.0, 45.0, z)


def first_road(x, z, cfg):
    """The old road outside the gate (#1189): two wheel ruts, a brim pushed up beside them, grass in the middle, holes, a shallow ditch on both
    sides. Everything runs along it and wanders; at its end the cars have turned round. Masks 0-1; y = how much higher or lower the ground is."""
    g, zero = cfg["road"], np.zeros_like(x)
    out = {k: zero for k in ("y", "rut", "mid", "mud", "hole", "ditch", "tread", "verge", "close")}
    edge = {"edge": {"line": cfg["edge"]["line"]}}
    pts = [np.array(p, float) for p in next(p for p in cfg["paths"] if p.get("road"))["pts"]]
    if not near((x.min(), z.min(), max(x.max() - x.min(), z.max() - z.min())), -4, pts[0][1] - 2, 18, 64):
        return out
    t = (pts[-1] - pts[-2]) / np.linalg.norm(pts[-1] - pts[-2])
    pts = pts + [pts[-1] + t * 9]                              # it once went on; now the wood stands on it
    best, s, al, L = np.full(x.shape, 99.0), zero, zero, 0.0
    for a, b in zip(pts, pts[1:]):
        n = np.linalg.norm(b - a)
        t = (b - a) / n
        f = np.clip((x - a[0]) * t[0] + (z - a[1]) * t[1], 0, n)
        dx, dz = x - a[0] - t[0] * f, z - a[1] - t[1] * f
        d = np.hypot(dx, dz)
        m = d < best
        best, s, al, L = np.where(m, d, best), np.where(m, np.sign(dx * t[1] - dz * t[0]) * d, s), np.where(m, L + f, al), L + n
    A3 = np.stack([x, zero, z], -1)
    w = lambda seed, cell, o=2: n3(A3, cell, seed, o)
    u = s + 0.5 * (w(301, 4.5) - 0.5) + 0.22 * (w(302, 0.5) - 0.5)
    on = ss(0.2, 1.8, al) * (1 - ss(-0.5, 2.5, wood_depth(x, z, edge)))
    half, wide = g["track"] / 2, g["rut"] * (0.55 + 1.1 * w(303, 1.1))
    rut = np.exp(-((np.abs(u) - half) / wide) ** 2)
    # here and there somebody drove round a hole: a second, shallower pair beside the first
    aside = ss(0.52, 0.62, w(304, 5.0))
    rut2 = np.exp(-((np.abs(u - 0.62) - half) / wide) ** 2) * aside * 0.7
    # and at the end everybody turned
    c = g["turn"]
    q = np.hypot(x - c["at"][0], z - c["at"][1]) + 2.2 * (w(305, 3.2) - 0.5) + 0.2 * (w(302, 0.5) - 0.5)
    ring = np.maximum(np.exp(-((q - c["r"]) / wide) ** 2), np.exp(-((q - c["r"] - g["track"]) / wide) ** 2) * 0.8) * ss(0.40, 0.56, w(306, 2.2)) * 0.8
    left = m_stub(g, al) if "more" in g else zero              # since the road goes on elsewhere nobody drives past the turning place here
    rut = np.maximum(np.maximum(rut, rut2) * (1 - 0.75 * left), ring) * on
    brim = np.exp(-((np.abs(np.abs(u) - half) - 0.33) / 0.10) ** 2) * (0.3 + w(307, 0.6)) * on * (1 - rut)
    churned = ss(c["r"] + g["track"] + 0.9, c["r"] + 0.6, q)
    mud = np.maximum(ss(1.30, 0.95, np.abs(u) + 0.6 * (w(308, 0.7) - 0.5)) * (1 - 0.7 * left), churned * 0.9) * on
    mid = ss(half - wide * 0.7, half - wide * 1.6, np.abs(u) + 0.10 * (w(309, 0.25) - 0.5)) * ss(0.22, 0.36, w(310, 1.7)) * (1 - 0.8 * churned) * on
    ditch = np.exp(-((np.abs(s + 0.7 * (w(311, 3.0) - 0.5)) - g["ditch"][0]) / g["ditch"][1]) ** 2) * ss(6.5, 9.5, al) * ss(23.0, 19.5, al) * (1 - rut) * (0.55 + 0.45 * ss(0.3, 0.5, w(312, 2.4)))
    # the wood wants its road back: weeds and matted grass come in from both sides in tongues, here up to the rut, there not at all
    verge = ss(half + 0.15, half + 0.55, np.abs(u) + 0.9 * (w(315, 1.4) - 0.5)) * ss(3.6, 2.4, np.abs(u)) * ss(0.34, 0.50, w(316, 2.6)) * (1 - churned) * on
    verge = np.maximum(verge, left * ss(0.25, 0.45, w(317, 1.2)) * ss(3.0, 2.0, np.abs(u)) * (1 - ring) * on)
    hole = zero
    for h in g["holes"]:
        hole = np.maximum(hole, ss(1.15, 0.5, np.hypot((x - h[0]) / h[2], (z - h[1]) / h[3]) + 0.8 * (w(313, 0.4) - 0.5)))
    tread = (np.sin(al * 2 * np.pi / 0.16 + np.abs(np.abs(u) - half) * 26) > 0.1) * ss(0.42, 0.52, w(314, 1.1)) * ss(0.55, 0.85, rut)
    y = -g["deep"][0] * rut + 0.022 * brim - g["deep"][1] * ditch - g["deep"][0] * hole * (1 - 0.5 * rut) + 0.018 * mid
    return {"y": y, "rut": rut, "mid": mid, "mud": mud, "hole": hole * on, "ditch": ditch, "tread": tread, "verge": verge, "close": zero}


def m_stub(g, al):
    return ss(*g["more"]["stub"], al)


def path_mask(x, z, cfg, wob):
    m, dist = np.zeros_like(x), np.full(x.shape, 99.0)
    box = (x.min(), z.min(), max(x.max() - x.min(), z.max() - z.min()))
    for p in cfg["paths"]:
        q = np.array(p["pts"], float)
        if not near(box, q[:, 0].min(), q[:, 1].min(), q[:, 0].max(), q[:, 1].max()):
            continue
        d, along = to_path(x, z, p["pts"])
        k = ss(p["w"] * 0.72, p["w"] * 0.28, d + 0.5 * wob)
        if p.get("road"):                                      # it has a look of its own: road(); here only where it leaves the yard
            k = k * ss(3.0, 0.8, along + 2 * wob)
        if "fade" in p:                                        # nobody walked on from here: the grass takes the path back
            k = k * ss(p["fade"][1], p["fade"][0], along + 6 * wob)
        m = np.maximum(m, k)
        dist = np.minimum(dist, d - p["w"] / 2)
    for s in cfg["spots"]:
        q = np.hypot((x - s["at"][0]) / s["r"][0], (z - s["at"][1]) / s["r"][1])
        m = np.maximum(m, 0.85 * ss(1.15, 0.6, q + 0.9 * wob))
        dist = np.minimum(dist, (q - 1) * min(s["r"]))
    return m, dist


def shape(x, z, cfg):
    """Height of the ground and the masks: bed, path, cleared plot, water, wetness."""
    g = cfg["ground"]
    P = np.stack([x, np.zeros_like(x), z], -1)
    wob = lambda s, c: n3(P, c, s) - 0.5
    y = 0.05 * wob(201, 0.9) + 0.03 * wob(202, 0.35)
    f = cfg["flat"]["rect"]
    flat = ss(-0.5, 0.35, np.minimum(np.minimum(x - f[0], f[2] - x), np.minimum(z - f[1], f[3] - z)) + 0.8 * wob(209, 0.6))
    y = y * (1 - 0.75 * flat)
    bed = np.zeros_like(x)
    box = (x.min(), z.min(), max(x.max() - x.min(), z.max() - z.min()))
    for i, (x0, z0, x1, z1) in enumerate(cfg["beds"]):
        if not near(box, x0, z0, x1, z1):
            continue
        r = np.random.default_rng(cfg["seed"] + i)
        d = np.minimum(np.minimum(x - x0, x1 - x), np.minimum(z - z0, z1 - z))
        m = ss(-0.02, 0.10, d)
        bed = np.maximum(bed, m)
        row = 0.5 + 0.5 * np.cos((z - z0) / (z1 - z0) * r.choice([4, 6, 6]) * np.pi + 1.5 * wob(203, 0.8))
        high = g["bed_height"] * r.uniform(0.6, 1.05)          # some have sunk almost flat
        y = np.where(m > 0, y * (1 - m) + m * (high * (0.55 + 0.45 * row) + 0.05 * wob(204, 0.25)), y)
    path, pd = path_mask(x, z, cfg, wob(206, 0.35))
    y = y - 0.035 * path * (1 - bed) + road(x, z, cfg)["y"]
    wet = np.full(x.shape, 9.0)
    for p in cfg["puddles"]:
        q = np.hypot(*pool(p, x, z)) + 0.75 * wob(207, 0.45)
        rim = ss(1.05, 1.30, q) * (ss(2.9, 2.3, q) if "ry" not in p else ss(2.0, 1.6, q))              # on a trodden path the water would spread to the edge of its picture (#949)
        y = y + (np.maximum(y, -0.016) - y) * rim
        y = y - 0.10 * ss(1.15, 0.45, q)
        wet = np.minimum(wet, q)
    return y * ss(0.0, 0.9, rim_of(x, z, g)) - 0.012, bed, path, flat, (y - 0.012 < cfg["water"] - 0.002) & (wet < 1.5), wet, pd


def pool(p, x, z):
    """A spot in the puddle's own frame, in its radii. ry turns it (a long one lies in a rut)."""
    a, dx, dz = np.radians(p.get("ry", 0)), x - p["at"][0], z - p["at"][1]
    return (dx * np.cos(a) - dz * np.sin(a)) / p["r"][0], (dx * np.sin(a) + dz * np.cos(a)) / p["r"][1]


def rim_of(x, z, g):
    """Metres to where the fine tiles end."""
    return np.max([np.minimum(np.minimum(x - a, c - x), np.minimum(z - b, d - z)) for a, b, c, d in g["fine"]], axis=0)


def scatter(cfg, per_m2, seed, box, margin=0.3):
    """The same leaves and blades whichever tile asks: drawn for the whole garden, then those near this box."""
    r = np.random.default_rng(seed)
    X0, Z0, S = -51.2, -51.2, 102.4                            # the garden as it was first painted: these must not move
    m = int(S * S * per_m2)
    q = np.stack([r.uniform(X0, X0 + S, m), r.uniform(Z0, Z0 + S, m), r.random(m), r.random(m), r.random(m)], 1)
    X1, Z1, S1 = cfg["ground"]["skirt"]                        # and more of them out to the end of the coarse pictures (#1189)
    m = int(S1 * S1 * per_m2)
    o = np.stack([r.uniform(X1, X1 + S1, m), r.uniform(Z1, Z1 + S1, m), r.random(m), r.random(m), r.random(m)], 1)
    q = np.concatenate([q, o[(np.abs(o[:, 0]) > -X0) | (np.abs(o[:, 1]) > -Z0)]])
    for i, (X2, Z2, W2, D2) in enumerate(cfg["ground"]["beyond"]):     # ... and where the road goes on past that end, each box with dice of its own
        if near(box, X2, Z2, X2 + W2, Z2 + D2, margin):
            r, m = np.random.default_rng(seed + 1 + 100 * i), int(W2 * D2 * per_m2)
            q = np.concatenate([q, np.stack([r.uniform(X2, X2 + W2, m), r.uniform(Z2, Z2 + D2, m), r.random(m), r.random(m), r.random(m)], 1)])
    k = (q[:, 0] > box[0] - margin) & (q[:, 0] < box[0] + box[2] + margin) & (q[:, 1] > box[1] - margin) & (q[:, 1] < box[1] + box[2] + margin)
    return q[k]


def paint(cfg, box):
    n = PX * SS
    c = (np.arange(n) + 0.5) / n * box[2]
    x, z = np.meshgrid(box[0] + c, box[1] + c)
    P = np.stack([x, np.zeros_like(x), z], -1)
    N = lambda s, cell, o=2: n3(P, cell, s, o)
    y, bed, path, flat, water, wet, pd = shape(x, z, cfg)
    coarse = box[2] > 30
    fine = np.kron(np.random.default_rng(int(9000 + box[0] * 7 + box[1] * 131)).random((PX, PX)), np.ones((SS, SS)))
    clod = N(211, 0.075, 3)
    relief = y + 0.030 * clod * (1 - 0.4 * flat) + 0.012 * N(212, 0.03, 1)

    def steps(d, _, at, k):
        """Footprints: along every path, two lanes; round the well and on the bare ground they go every way."""
        for i, p in enumerate(cfg["paths"]):
            if p.get("road"):
                continue
            r2, side = np.random.default_rng(cfg["seed"] * 3 + i), 1
            pts = [np.array(q, float) for q in p["pts"]]
            prints = []
            for a, b in zip(pts, pts[1:]):
                t = (b - a) / np.linalg.norm(b - a)
                for s in np.arange(0.1, np.linalg.norm(b - a), 0.33 if p["w"] < 1.5 else 0.24):
                    for lane in (0, 1):
                        q = a + t * (s + r2.uniform(-0.1, 0.1)) + np.array([-t[1], t[0]]) * (side * 0.11 + r2.normal(0, 0.15 * p["w"]))
                        side = -side
                        prints.append((q, np.arctan2(t[1], t[0]) + r2.normal(0, 0.22)))
            stamp(d, prints, at, k)
        r2 = np.random.default_rng(cfg["seed"] * 5)
        for s in cfg["spots"]:
            stamp(d, [(np.array([s["at"][0] + r2.normal(0, 0.42) * s["r"][0], s["at"][1] + r2.normal(0, 0.42) * s["r"][1]]), r2.uniform(0, 6.3)) for _ in range(int(14 * s["r"][0] * s["r"][1]))], at, k)

    def stamp(d, prints, at, k):
        for q, an in prints:
            if not (box[0] - 0.3 < q[0] < box[0] + box[2] + 0.3 and box[1] - 0.3 < q[1] < box[1] + box[2] + 0.3):
                continue
            f = np.array([np.cos(an), np.sin(an)])
            for off, w in ((0.0, 0.052), (0.05, 0.055), (0.10, 0.05), (-0.09, 0.042)):
                u, v = at(*(q + f * off))
                d.ellipse([u - w * k, v - w * k, u + w * k, v + w * k], fill=255)
    foot = marks(n, box, 5, steps)
    relief = relief - 0.028 * foot
    gy, gx = np.gradient(relief, box[2] / n)
    light = np.clip(-0.75 * gx - 0.55 * gy, -0.6, 0.6)
    broad = N(224, 7.0, 3) - 0.5                               # one end of the garden is wetter and blacker than the other
    t = 0.40 + 0.55 * (N(213, 1.3, 3) - 0.5) + 0.30 * broad + 0.42 * (clod - 0.5) + 0.26 * (fine - 0.5) + 0.55 * light
    rgb = ramp(t, "COAL GUARD_BOOTS MUD SOOT ROBINIA_BARK CINDER MORTAR_DARK".split())
    rgb = mix(rgb, ramp(t - 0.06, "COAL GUARD_BOOTS MUD SOOT ROBINIA_BARK WOOD_DARK".split()), bed)
    # the cleared plot: scraped earth, paler, with the marks of a rake across it
    rake = 0.10 * np.sin((x * 0.96 + z * 0.28) * 34 + 5 * N(225, 0.7)) * (N(226, 0.5) > 0.42)
    rgb = mix(rgb, ramp(t + rake + 0.10, "GUARD_BOOTS MUD SOOT ROBINIA_BARK CINDER MORTAR_DARK DIRT".split()), flat * 0.85)
    clay = ramp(t - 0.02 + 0.55 * (N(222, 0.45, 3) - 0.5) + 0.25 * (fine - 0.5) - 0.16 * foot, "ROBINIA_BARK MORTAR_DARK DIRT CONCRETE_DARK SILICATE_DARK".split())
    worn = path * (1 - bed)
    rgb = mix(rgb, clay, worn * (0.55 + 0.45 * N(214, 0.4)))
    rgb = mix(rgb, "GUARD_BOOTS", foot * worn * 0.45)

    hx, hz = cfg["fence"]["half"]
    # the road (#1189): black wet ruts with the print of tyres, a paler brim, dirt in between
    R = road(x, z, cfg)
    deep = wood_depth(x, z, cfg)
    dirt = ramp(t + 0.06 + 0.35 * (N(222, 0.45, 3) - 0.5) + 0.8 * R["y"], "GUARD_BOOTS MUD SOOT ROBINIA_BARK CINDER MORTAR_DARK DIRT".split())
    rgb = mix(rgb, dirt, R["mud"] * 0.9)
    rgb = mix(rgb, ramp(t - 0.10 + 0.16 * R["tread"], "COAL GUARD_BOOTS COAL MUD GUARD_BOOTS SOOT ROBINIA_BARK CINDER".split()), np.maximum(ss(0.35, 0.75, R["rut"]), 0.85 * R["hole"]))
    # beside it nobody drives: matted black-brown and mossy ground, a wet line where the ditch was, the same dead stuff between the ruts
    beside = ss(-0.2, 1.0, z - hz) * (1 - np.clip(R["mud"] * 1.1, 0, 1)) * ss(0.36, 0.56, N(230, 2.3, 3) + 0.25 * R["ditch"])
    rgb = mix(rgb, ramp(t - 0.04, "COAL GUARD_BOOTS MUD OIL_GREEN_DARK SOOT GRASS_DARK ROBINIA_BARK".split()), np.maximum(np.maximum(beside * 0.8, R["mid"] * 0.9), R["verge"] * 0.75))
    rgb = mix(rgb, ramp(t - 0.14, "COAL GUARD_BOOTS COAL MUD SOOT".split()), ss(0.3, 0.7, R["ditch"]) * 0.85)

    # dead grass, matted: thick along the edges of the plots and by the fence, none on paths, beds and the cleared plot
    bare = np.maximum(R["mud"] * (1 - R["mid"]) * (1 - R["verge"]), np.maximum(R["rut"], R["hole"]))
    foot_of_wood = np.exp(-((deep + 0.6) / 1.5) ** 2)
    out = (1 - path) * (1 - bed) * (1 - 0.8 * flat) * (1 - np.clip(bare * 1.15, 0, 1)) * ss(4.0, 0.5, deep)
    rim = np.minimum(np.abs(np.abs(x) - hx) + 9 * (np.abs(z) > hz + 0.6), np.abs(np.abs(z) - hz) + 9 * (np.abs(x) > hx + 0.6))
    outside = ss(-0.3, 1.2, np.maximum(np.abs(x) - hx, np.abs(z) - hz))
    turf = ss(0.50, 0.74, N(215, 0.9, 3) + 0.10 * ss(0.4, 2.4, pd) + 0.10 * broad + 0.16 * ss(1.3, 0.2, rim) + 0.12 * outside
              + 0.45 * R["mid"] + 0.32 * R["verge"] + 0.10 * beside + 0.30 * foot_of_wood + 0.22 * R["ditch"]) * out

    def blades(d, _, at, k):
        for px, pz, a, L, v in scatter(cfg, 130 if not coarse else 9, 7, box):
            a, L = 0.7 + 1.55 * (a - 0.5) * 2, 0.06 + 0.14 * L
            d.line([at(px, pz), at(px + L * np.cos(a), pz + L * np.sin(a))], fill=int(90 + 165 * v), width=max(1, int(0.022 * k)))
    b = marks(n, box, 7, blades)
    grass = ramp(b + 0.25 * (N(216, 0.5) - 0.5), "GUARD_BOOTS WOOD_DARK ROBINIA_BARK WOOD CINDER WOOL_DARK".split())
    rgb = mix(rgb, "WOOD_DARK", turf * 0.35)
    rgb = mix(rgb, grass, (b > 0.3) * ss(0.25, 0.6, turf + 0.3 * (fine - 0.5)) * 0.9)

    # leaves: under the trees, blown against the fence, thick under the wood outside, a few everywhere
    pile = 0.10 + 0.55 * np.exp(-(rim / 0.4) ** 2) * (N(227, 2.2) > 0.42) + 0.35 * outside * (1 - (z > hz) * (1 - 1.5 * ss(0.44, 0.60, N(231, 1.5, 3)))) * (1 - 0.8 * R["mud"])
    pile = pile - 0.25 * R["rut"] + 0.25 * R["ditch"] + 0.25 * foot_of_wood
    for t2 in cfg["things"]:
        if t2["set"] in ("trees", "yard"):
            o = t2.get("body", {}).get("off", [0, 0])
            pile = pile + 0.85 * np.exp(-((x - t2["at"][0] - o[0]) ** 2 + (z - t2["at"][1] - o[1]) ** 2) / 1.8 ** 2)

    def leaves(d, _, at, k):
        for px, pz, a, v, _u in scatter(cfg, 55 if not coarse else 5, 9, box):
            q = turn(0, a * 180, 0)
            pts = [q @ A(*w) for w in ((-0.040, 0, 0), (0, 0, -0.024), (0.045, 0, 0), (0, 0, 0.024))]
            d.polygon([at(px + w[0], pz + w[2]) for w in pts], fill=int(60 + 195 * v))
    lf = marks(n, box, 9, leaves)
    m = (lf > 0.2) & (pile * 1.15 + 0.5 * (N(217, 0.3) - 0.5) > lf * 0.62 + 0.10) & ~water
    rgb = mix(rgb, "COAL", (np.roll(np.roll(m, 2, 0), 2, 1) & ~m) * 0.5)
    rgb = mix(rgb, ramp((lf * 7.3) % 1, "BRICK_SOOT RUST WOOD VARNISH WOOL_DARK STRAW WOOD_DARK".split()), m * 0.92)
    fallen = R["close"] * (lf > 0.2) * (N(232, 1.7, 3) + 0.15 * (fine - 0.5) > 0.56) * (1 - 0.7 * R["rut"]) * ~water * ~m   # under close trees they lie on the road too
    rgb = mix(rgb, ramp((lf * 7.3) % 1, "BRICK_SOOT RUST WOOD WOOD_DARK WOOL_DARK VARNISH WOOD_DARK".split()), fallen * 0.85)
    chip = (N(218, 0.045, 1) > 0.86) * ss(0.2, 0.8, path + 0.3 * N(219, 1.0) + 0.35 * flat + 0.9 * R["hole"] + 0.35 * R["mud"] * (N(228, 2.6) > 0.5))
    rgb = mix(rgb, ramp(fine, ["CONCRETE_DARK", "SILICATE_DARK", "BRICK_SOOT"]), chip * 0.85)
    lit = litter(x, z, cfg)                                    # where you stand close by day: needles, twigs and wet leaves, or the floor shows as a black hole between the trunks
    needles = ramp(0.30 + 0.9 * (clod - 0.5) + 0.7 * (N(233, 1.1, 3) - 0.5) + 0.3 * (fine - 0.5), "GUARD_BOOTS MUD SOOT WOOD_DARK ROBINIA_BARK CINDER WOOD".split())
    rgb = mix(rgb, needles, lit * ss(-0.5, 1.5, deep) * (1 - 0.75 * m))
    rgb = rgb * (1 - (0.62 - 0.20 * lit) * ss(-3.2, 2.2, deep + 2.4 * (N(229, 0.9) - 0.5)))[..., None]   # under the trees: black needles, no light
    rgb = rgb * (1 - (0.65 - 0.42 * lit) * ss(1.5, 5.0, deep))[..., None]
    rgb = rgb * (1 - cfg["road"].get("more", {}).get("shade", 0) * R["close"])[..., None]
    rgb = rgb * (1 - 0.42 * ss(1.7, 0.9, wet))[..., None]

    # damp black under everything that stands here
    dark = np.zeros_like(x)
    for bx, bz, hw, hd, ry in bodies(cfg):
        reach = max(hw, hd) + 1
        if not near(box, bx - reach, bz - reach, bx + reach, bz + reach, 0):
            continue
        B = turn(0, ry, 0)
        lx, lz = (x - bx) * B[0, 0] + (z - bz) * B[2, 0], (x - bx) * B[0, 2] + (z - bz) * B[2, 2]
        d = np.hypot(np.maximum(np.abs(lx) - hw, 0), np.maximum(np.abs(lz) - hd, 0))
        dark = np.maximum(dark, ss(0.42, 0.0, d + 0.25 * (N(220, 0.2) - 0.5)))
    rgb = rgb * (1 - 0.55 * dark)[..., None]
    rgb = np.clip(rgb * 1.6, 0, 1)
    return np.dstack([resize(rgb[..., i], PX, PX, Image.BOX) for i in range(3)])


def dissolve(cfg, box, pic, coarse, strips):
    """The last two metres of the fine ground break up into the coarser picture round it, texel by texel in ragged clumps (#1189): no straight join."""
    g = cfg["ground"]
    X0, Z0, S = g["skirt"]
    c = (np.arange(PX) + 0.5) / PX * box[2]
    x, z = np.meshgrid(box[0] + c, box[1] + c)
    k = S / (2 * PX)                                           # one coarse texel in metres
    i, j = np.floor((z - Z0) / k).astype(int), np.floor((x - X0) / k).astype(int)
    P = np.stack([X0 + (j + 0.5) * k, np.zeros_like(x), Z0 + (i + 0.5) * k], -1)
    e = rim_of(P[..., 0], P[..., 2], g)
    if e.min() > 2.2:
        return pic
    m = e / 2.1 < 0.12 + 0.95 * (0.6 * n3(P, 0.7, 241, 2) + 0.4 * np.random.default_rng(242).random((2 * PX, 2 * PX))[i % (2 * PX), j % (2 * PX)]) - 0.08
    all4 = np.concatenate([np.concatenate(coarse[:2], 1), np.concatenate(coarse[2:], 1)], 0)
    out = all4[np.clip(i, 0, 2 * PX - 1), np.clip(j, 0, 2 * PX - 1)]
    for (a, b, s), p in strips:
        u, v = np.floor((x - a) / s * PX).astype(int), np.floor((z - b) / s * PX).astype(int)
        q = (u >= 0) & (v >= 0) & (u < PX) & (v < PX)
        out[q] = p[v[q], u[q]]
    return np.where(m[..., None], out, pic)


PUDDLES = 16   # so many lie in one picture


def water(cfg, first=0):
    """The puddles from this one on in one picture, four to a row, 128 px each. In the garden the sample's black water, streaks of cold sky, scum at the shore; on the
    road (ry) black water with a torn muddy shore: alpha 1 = water, 0.7 = wet mud round it, 0 = nothing (shaders/plots_puddle.gdshader)."""
    m, pics = 128, []
    for i, p in list(enumerate(cfg["puddles"]))[first:first + PUDDLES]:
        n = m if "ry" in p else 64
        w, h = p["r"][0] * 3.2, p["r"][1] * 3.2
        x, z = np.meshgrid(-w / 2 + (np.arange(n) + 0.5) / n * w, -h / 2 + (np.arange(n) + 0.5) / n * h)
        a = np.radians(p.get("ry", 0))
        x, z = p["at"][0] + x * np.cos(a) + z * np.sin(a), p["at"][1] - x * np.sin(a) + z * np.cos(a)
        P = np.stack([x, np.zeros_like(x), z], -1)
        q = shape(x, z, cfg)
        y, wet = q[0], q[5]
        fine = np.random.default_rng(3 + i).random((n, n))
        if "ry" not in p:
            t = 0.52 + 0.8 * (n3(P, (0.5, 1, 0.10), 231, 3) - 0.5) + 0.12 * (fine - 0.5)
            rgb = ramp(t, "COAL DITCH_WATER FLOOR_DARK GLASS_DIRTY FLOOR_DARK ETERNIT_DARK ETERNIT".split())
            rgb = mix(rgb, "MUD", ss(-0.030, 0.0, y - cfg["water"]) * 0.8)
            rgb = mix(rgb, ramp(fine, ["BRICK_SOOT", "WOOL_DARK", "RUST"]), (n3(P, 0.07, 232) > 0.80) * 0.9)
            pics.append(np.kron(np.concatenate([rgb, np.ones((n, n, 1))], 2), np.ones((2, 2, 1))))
            continue
        clod, crumb = n3(P, 0.16, 234, 2) - 0.5, n3(P, 0.045, 235, 1) - 0.5
        deep = -0.034 - y - 0.030 * clod - 0.016 * crumb       # metres under water; clods and torn turf stand out of it at the shore
        deep = np.minimum(deep, (1.22 + 0.5 * clod - wet) * 0.05)
        rgb = ramp(0.45 + 0.9 * (n3(P, 0.5, 233, 2) - 0.5) + 0.10 * (fine - 0.5), "NEAR_BLACK COAL COAL GUARD_BOOTS DITCH_WATER".split())
        rgb = mix(rgb, "MUD", ss(0.012, 0.0, deep + 0.004 * (fine - 0.5)) * 0.8)     # the bottom shows where it is shallow
        leaf = (n3(P, 0.05, 232, 1) > 0.80) & (n3(P, 0.6, 236, 2) + 0.25 * ss(0.03, 0.0, deep) > 0.68)   # blown together in one corner
        rgb = mix(rgb, ramp(fine, ["BRICK_SOOT", "WOOL_DARK", "WOOD_DARK"]), leaf * 0.9)
        shore = ramp(0.45 + 1.1 * crumb + 0.8 * clod + 0.25 * (fine - 0.5), "COAL GUARD_BOOTS COAL GUARD_BOOTS MUD SOOT ROBINIA_BARK".split())
        rgb = np.where((deep > 0)[..., None], rgb, shore)
        mud = deep + 0.016 + 0.022 * (n3(P, 0.09, 237, 2) - 0.5) + 0.006 * (fine - 0.5) > 0
        a_ = np.where((deep > 0) & ~leaf, 1.0, np.where(mud & (wet < 1.5), 0.7, 0.0))[..., None]
        pics.append(np.concatenate([rgb, a_], 2))
    pics += [np.zeros((m, m, 4))] * (PUDDLES - len(pics))
    return np.concatenate([np.concatenate(pics[i:i + 4], 1) for i in range(0, PUDDLES, 4)], 0)


def tile_box(cfg, i, k):
    g = cfg["ground"]
    return (g["corner"][0] + k * g["tile"], g["corner"][1] + i * g["tile"], g["tile"])


def thinned(sx, sz, Y, wet, v, flat):
    """Blocks of 2 x 2 cells that are flat to within `flat` metres, as one square each: triangles, and which cells they replace (none by a puddle: soil would come up through the thin water). Beside a block that keeps
    its four cells the square is a fan with a corner in the middle of that side, so no crack opens. Blocks at the rim of the tile stay as they are."""
    zi, xi = np.where(sz)[0], np.where(sx)[0]
    lo = {}
    for i0, i1 in zip(zi[1:-2], zi[2:-1]):
        for k0, k1 in zip(xi[1:-2], xi[2:-1]):
            if i1 - i0 == 2 and k1 - k0 == 2 and not wet[i0:i1 + 1, k0:k1 + 1].any():
                q = Y[i0:i1 + 1, k0:k1 + 1]
                a, b, c, d = q[0, 0], q[0, 2], q[2, 0], q[2, 2]
                plane = A([a, (a + b) / 2, b], [(a + c) / 2, (a + b + c + d) / 4, (b + d) / 2], [c, (c + d) / 2, d])
                if np.abs(q - plane).max() < flat:
                    lo[i0, k0] = True
    tri, whole = [], np.zeros((len(sz) - 1, len(sx) - 1), bool)
    for i, k in lo:
        whole[i:i + 2, k:k + 2] = True
        ring = [(i, k)]
        for side, mid, end in (((i - 2, k), (i, k + 1), (i, k + 2)), ((i, k + 2), (i + 1, k + 2), (i + 2, k + 2)), ((i + 2, k), (i + 2, k + 1), (i + 2, k)), ((i, k - 2), (i + 1, k), (i, k))):
            ring += ([] if side in lo else [mid]) + [end]
        if len(ring) == 5:
            tri += [v(*ring[0]), v(*ring[1]), v(*ring[2]), v(*ring[0]), v(*ring[2]), v(*ring[3])]
        else:
            for p, q in zip(ring, ring[1:]):
                tri += [v(i + 1, k + 1), v(*p), v(*q)]
    return tri, whole


def tile_mesh(cfg, box, cells=0):
    """Bumpy ground of one tile, counted from its own middle. cells: twice as many under the road, or its ruts would be lost.
    The lines of every mesh lie on one grid over the whole garden, also under a tile that begins between two of them (it gets that line and the next one
    closer together), so neighbours have the same corners along their shared edge and no crack opens (#1189; test/plots_site_test.gd _seams)."""
    g = cfg["ground"]
    m, big = cells or g["cells"], g["tile"] / g["cells"]
    fine = m // g["cells"]

    def lines(a, zero):                                        # where the mesh is cut, and which of these every neighbour has too
        n = np.arange(np.ceil((a - zero) / big - 1e-6), np.floor((a + box[2] - zero) / big + 1e-6) + 1)
        c = zero + np.arange(n[0] * fine, n[-1] * fine + 1) * (big / fine)
        own = np.concatenate([[a], c, [a + box[2]]])
        shared = np.concatenate([[True], np.arange(len(c)) % fine == 0, [True]])
        keep = np.concatenate([[True], (c > a + 1e-6) & (c < a + box[2] - 1e-6), [True]])
        return own[keep], shared[keep]
    (xs, sx), (zs, sz) = lines(box[0], g["corner"][0]), lines(box[1], g["corner"][1])
    X, Z = np.meshgrid(xs, zs)
    e, h = 0.05, lambda x, z: shape(x, z, cfg)[0]
    Y = np.where(rim_of(X, Z, g) < big - 1e-3, -0.012, h(X, Z))  # flat for one step where the fine tiles end: the flat pictures begin there
    for k in (0, -1):                                          # a tile whose corner lies between two lines: the neighbour's edge runs straight past it
        x0 = g["corner"][0] + np.floor((xs[k] - g["corner"][0]) / big + 1e-6) * big
        f = (xs[k] - x0) / big
        for i in (0, -1):
            if f > 1e-3 and rim_of(X[i, k], Z[i, k], g) >= big:
                Y[i, k] = (1 - f) * float(h(np.array([[x0]]), Z[i:][:1, :1])[0, 0]) + f * float(h(np.array([[x0 + big]]), Z[i:][:1, :1])[0, 0])
    nr = np.stack([(h(X - e, Z) - h(X + e, Z)) / (2 * e), np.ones_like(X), (h(X, Z - e) - h(X, Z + e)) / (2 * e)], -1)
    nr /= np.linalg.norm(nr, axis=-1)[..., None]
    for i in (0, -1):                                          # a line only the fine mesh has does not reach the edge: its end is drawn back to the last shared one
        for k in np.where(~sx)[0]:
            X[i, k], Y[i, k], nr[i, k] = X[i, k - 1], Y[i, k - 1], nr[i, k - 1]
        for k in np.where(~sz)[0]:
            Z[k, i], Y[k, i], nr[k, i] = Z[k - 1, i], Y[k - 1, i], nr[k - 1, i]
    mx, mz = box[0] + box[2] / 2, box[1] + box[2] / 2
    v = lambda i, k: (A(X[i, k] - mx, Y[i, k], Z[i, k] - mz), nr[i, k], ((X[i, k] - box[0]) / box[2], (Z[i, k] - box[1]) / box[2]))
    tri, whole = [], np.zeros((len(zs) - 1, len(xs) - 1), bool)
    wet = np.any([np.hypot(X - p["at"][0], Z - p["at"][1]) < max(p["r"]) * 1.6 for p in cfg["puddles"]], 0)
    if fine == 2 and "flat" in g and box[1] > 50:              # in the wood fine only where the ground is not flat (the title screen shows the tiles before it)
        tri, whole = thinned(sx, sz, Y, wet, v, g["flat"])
    for i in range(len(zs) - 1):
        for k in range(len(xs) - 1):
            if whole[i, k]:
                continue
            a, b, d, f = v(i, k), v(i, k + 1), v(i + 1, k + 1), v(i + 1, k)
            for t in ([a, b, d], [a, d, f]) if (i + k) % 2 else ([a, b, f], [b, d, f]):
                if np.linalg.norm(np.cross(t[1][0] - t[0][0], t[2][0] - t[0][0])) > 1e-7:
                    tri += t
    return tri
