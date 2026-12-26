"""The chain-link fence round depot 6's old water works (#1125), set "mesh_fence" of bake_depot_props.py. The night car park's fence
(carpark_shapes.py) twenty years on: brown with rust, sagging, dead weeds at its foot and dry creepers grown into the wire.

Placed by scripts/depot6/depot6_mesh_fence.gd, in whole stretches of 2.5 m. A piece's frame: origin on the ground at the start of its
stretch, +x along the fence, +z outside, y up. Any span follows any: the mesh and the barbed wires always start and end on the same points,
only the posts lean. The collider is the game's own box; in "torn" x 0.45..2.05 stays open up to 1.9 m.
"""
import numpy as np
from cellar_props_kit import A, mix, ramp, ss
from cellar_props_shapes import beam, netting
from plots_shapes import broken_concrete, rust_run

L, H = 2.5, 1.95                                                   # one stretch; how high the mesh hangs at a post
ZINC, GREEN = ("LEAD_GREY", "CINDER"), ("PAINT_GREEN_FADED", "OIL_GREEN_DARK")
DENS = 1.3                                                         # a wire is then a little over one texel wide
WIRES = ((0.30, 0.19), (0.16, 0.10))                               # the barbed wires over the mesh: up, out along the arm
STEMS, LEAVES = ["ROBINIA_BARK", "WOOD", "DIRT", "STRAW"], ["LOCUST_POD", "VARNISH", "DIRT", "STRAW"]


def brown(c, own=0):
    """Rust twenty years old: dark and brown. The kit's own runs to orange, and wire that thin glows red in the torch."""
    return ramp(0.75 * c.n(0.14, 141 + own, 3) + 0.35 * (c.fine - 0.5) + 0.12, ["SOOT", "RUST", "LOCUST_POD", "RUST", "WOOD", "VARNISH"])


def aged(c, rgb):
    red = ss(0.04, 0.14, rgb[..., 0] - rgb[..., 2])                # only where the paint is gone
    return mix(rgb * (1 - 0.85 * red[..., None]) + brown(c) * 0.85 * red[..., None], "RUST_BRIGHT", red * (c.fine > 0.9) * 0.4)


def creeper(c, own, roots):
    """Dry creepers: (stems, leaves) as masks. roots: (x, how high, how many stems) along the foot of the sheet."""
    r, stems, twigs, leaves = np.random.default_rng(900 + own), [], [], np.zeros(c.u.shape)
    for x, up, many in roots:
        for _ in range(many):
            u, v, line, top = x + r.normal(0, 0.07), c.h, [], c.h - up * r.uniform(0.45, 1.0)
            lean = r.normal(0, 0.35)
            while v > top:
                line.append((u, v))
                u, v = u + (lean + r.normal(0, 0.7)) * 0.07, v - r.uniform(0.04, 0.09)
                if r.random() < 0.45:
                    a = r.choice([-1, 1]) * r.uniform(0.05, 0.16)
                    twigs.append([(u, v), (u + a * 0.6, v - 0.03), (u + a, v + r.uniform(-0.05, 0.06))])
                if r.random() < 0.62:
                    q, w = r.uniform(0, 6.3), r.uniform(0.016, 0.034)
                    a, b = u + r.normal(0, 0.05), v + r.normal(0, 0.04)
                    leaves = np.maximum(leaves, c.poly([(a + w * k * np.cos(q + t), b + w * k * np.sin(q + t)) for t, k in ((0, 1.3), (1.5, 0.7), (3.0, 1.0), (4.6, 0.8))]))
            stems.append(line)
    return np.maximum(c.strokes([s for s in stems if len(s) > 1], 0.016), c.strokes(twigs, 0.011) if twigs else 0), leaves


def wire(own, roots=(), cut=None, patch=None):
    """The mesh of one stretch: rust from the wet foot up and in blotches, three straining wires, creepers. cut: what of it is left."""
    def f(c, rgb):
        low = ss(1.2, 0.1, c.P[..., 1])
        zinc = ramp(c.n(0.2, 114 + own) + 0.3 * (c.fine - 0.5), ["CINDER", "LEAD_GREY", "SILICATE_DARK"])
        bad = ss(0.36, 0.56, c.n(0.4, 111 + own, 3) + 0.22 * low)[..., None]     # where the zinc is long gone
        rgb = zinc * (1 - bad) + brown(c, own) * bad
        rgb, m = netting(c, rgb, None, 0.105, 0.0140)
        for i, v in enumerate((0.03, c.h * 0.48, c.h - 0.06)):     # straining wires, wound into the mesh
            d = np.abs(c.v - v - 0.012 * np.sin(c.u * 3 + own + i))
            rgb, m = mix(rgb, "RUST", (d < 0.008) * 0.7), np.maximum(m, d < 0.0068)
        m = m * ~((c.v > c.h - 0.09) & (c.n(0.10, 113 + own, 2) > 0.60))   # its foot is eaten away
        if patch:                                                  # a hole somebody closed long ago: a rusty tin plate wired on
            u, v, w, h = patch
            inside = c.rect(u, c.h - v - h, u + w, c.h - v, 0.012)
            tin = mix(ramp(c.n(0.09, 115 + own, 3), ["SOOT", "RUST", "LOCUST_POD", "RUST", "VARNISH"]), "LEAD_GREY", ss(0.55, 0.7, c.n(0.16, 116 + own, 2)) * 0.6)
            for i in range(1, 6):                                  # pressed ribs
                tin = mix(tin, "SOOT", (np.abs(c.u - u - w * i / 6) < 0.007) * 0.55)
            rgb, m = rgb * (1 - inside[..., None]) + tin * inside[..., None], np.maximum(m, inside)
            for a, b in ((0.04, 0.05), (w - 0.05, 0.04), (0.05, h - 0.06), (w - 0.04, h - 0.05)):
                rgb = mix(rgb, "COAL", c.disc(u + a, c.h - v - h + b, 0.014))
                rgb = rust_run(c, rgb, u + a, c.h - v - h + b, 0.22, 0.014, inside * 0.8)
        if cut is not None:
            m = m * cut(c)
        if roots:
            stem, leaf = creeper(c, own, roots)
            rgb = mix(rgb, ramp(c.n(0.06, 117) * 0.6 + c.fine * 0.4, STEMS), stem)
            rgb = mix(rgb, ramp(c.n(0.05, 118) * 0.7 + c.fine * 0.35, LEAVES), leaf)
            m = np.maximum(m, np.maximum(stem, leaf) > 0.5)
        return rgb, m
    return f


def sheet(S, g, own, **k):
    S.grid(g, "metal", paint=ZINC, amount=0.72, decal=wire(own * 7, **k), layer="cut", dens=DENS, dust=0, dirt=0.5, damp=0.5)


def barbed(S, path, own):
    """A rusty line through path (world points); its barbs stand at uneven distances."""
    def f(c, rgb):
        r, x, barbs = np.random.default_rng(own), 0.05, []
        while x < c.w:
            for q in (-0.012, 0.012):
                barbs.append([(x + q, c.h * 0.06), (x - q * 0.6, c.h * 0.94)])
            x += r.uniform(0.09, 0.15)
        m = np.maximum(np.abs(c.v - c.h / 2) < 0.0105, c.strokes(barbs, 0.009) > 0.5)
        return brown(c, own), m.astype(float)
    P = np.array(path, float)
    t = np.gradient(P, axis=0)
    side = np.array([(-b[1], b[0], 0) / max(np.hypot(b[0], b[1]), 1e-6) for b in t]) * 0.030
    S.grid([P + side, P - side], "metal", layer="cut", amount=0.9, dens=DENS, dust=0, dirt=0, decal=f)


def hanging(S, i, drop, n=6):
    up, out = WIRES[i]
    return [(L * k / (n - 1), H + up - drop * np.sin(np.pi * k / (n - 1)), out) for k in range(n)]


def weeds(S, x0, x1, z, high, own, turn=0.0):
    """One card of dead stalks: nettle, mugwort and long grass left standing from last summer."""
    def f(c, rgb):
        r = np.random.default_rng(700 + own)
        thin, fat, heads = [], [], []
        for _ in range(int(c.w * 34)):
            u, h = r.uniform(0.06, c.w - 0.06), c.h * r.uniform(0.25, 0.75) * r.uniform(0.6, 1.0)
            bend = r.normal(0, 0.10)
            thin.append([(u, c.h), (u + bend * 0.4, c.h - h * 0.6), (u + bend, c.h - h)])
        for _ in range(int(c.w * 6) + 1):
            u, h, bend = r.uniform(0.12, c.w - 0.12), c.h * r.uniform(0.6, 0.97), r.normal(0, 0.07)
            fat.append([(u, c.h), (u + bend * 0.3, c.h - h * 0.5), (u + bend, c.h - h)])
            for k in np.arange(0.35, 1.0, 0.09):
                a, q = u + bend * k * k, r.choice([-1, 1]) * r.uniform(0.02, 0.065)
                heads.append([(a, c.h - h * k), (a + q, c.h - h * k - 0.03)])
        a, b, d = c.strokes(thin, 0.011), c.strokes(fat, 0.015), c.strokes(heads, 0.017)
        g = ramp(0.55 * c.n((0.03, 0.5, 0.03), 119 + own) + 0.35 * c.fine + 0.25 * ss(0.0, 0.5, c.P[..., 1]), ["WOOD_DARK", "DIRT", "STRAW", "WOOL"])
        g = mix(g, ramp(c.fine, ["ROBINIA_BARK", "LOCUST_POD", "VARNISH"]), np.maximum(b * 0.8, d))
        return g, (np.maximum(np.maximum(a, b), d) > 0.5).astype(float)
    m = (x0 + x1) / 2
    S.grid([[(x0, high, z + 0.05 - turn), (m, high, z + 0.10), (x1, high, z + 0.05 + turn)], [(x0, -0.02, z - turn), (m, -0.02, z + 0.02), (x1, -0.02, z + turn)]],
           "stuff", layer="cut", dens=1.2, dust=0, dirt=0.4, damp=0.6, decal=f)


def post(S, lx, lz, burst=True):
    """Concrete, leaning lx along the fence and lz outwards at its top, with the iron arm for the barbed wires."""
    def old(c, rgb):
        rgb = broken_concrete(c, rgb) if burst else rgb
        y = c.P[..., 1]
        rgb = mix(rgb, "TAR", ss(0.45, 0.75, c.n((0.05, 0.9, 0.05), 124)) * 0.45)
        rgb = mix(rgb, ramp(c.fine, ["GRASS_DULL", "MOSS"]), ss(0.55, 0.1, y - 0.5 * (c.n(0.12, 125, 2) - 0.5)) * 0.6)
        for i, h in enumerate((H - 0.04, H * 0.52, 0.10)):         # the wire that ties the mesh on, and its rust
            rgb = mix(rgb, "RUST", ss(0.16, 0.0, h - y) * (y < h) * ss(0.4, 0.6, c.n((0.03, 0.5, 0.03), 126 + i)) * 0.8)
            rgb = mix(rgb, "RUST", (np.abs(y - h) < 0.010) * 0.9)
        return rgb
    tip = A(lx, H + 0.04, lz)
    beam(S, tip * -0.06, tip, (0.10, 0.12), "concrete", j=0.012, decal=old, skip="-y", dens=1.0, gain=0.84)
    # the arm bends back to where the wires run, however the post leans
    beam(S, tip * 0.96, A(lx * 0.3, H + 0.33, 0.21), (0.03, 0.03), "metal", amount=0.9, dens=1.0, skip="-y", decal=aged)


def span(S, i, sag, belly, lean, roots=(), plants=(), snapped=False, patch=None):
    r = S.rng
    S.piece("span%d" % i)
    post(S, *lean)
    g = []
    for q in range(6):
        y, row = q / 5, []
        for k in range(8):
            t = k / 7
            slack = np.sin(np.pi * t) ** 0.8
            p = A(t * L, (H - 0.03) * (1 - y) + 0.012, 0)
            p[1] -= sag * slack * (1 - y) ** 1.6 * (1 + 0.35 * np.sin(5 * t + i * 2))
            p[2] += belly * slack * np.sin(np.pi * min(y * 1.15, 1)) + r.normal(0, 0.010) * slack
            if q == 5:                                             # its foot curls up here and there
                p += A(0, 0.05 * max(0, np.sin(4.4 * t + 1.9 * i)), 0.07 * np.sin(7 * t + i)) * slack
            row.append(p)
        g.append(row)
    sheet(S, g, i, roots=roots, patch=patch)
    barbed(S, hanging(S, 0, r.uniform(0.05, 0.14)), 40 + i)
    if snapped:                                                    # the lower one rusted through and hangs down the mesh
        y, z = H + WIRES[1][0], WIRES[1][1]
        barbed(S, [(0, y, z), (0.30, y - 0.16, z + 0.03), (0.52, y - 0.60, z + 0.08), (0.60, y - 1.10, z + 0.09), (0.74, y - 1.50, z + 0.13)], 50 + i)
        barbed(S, [(2.08, y - 0.55, z + 0.05), (2.24, y - 0.20, z + 0.04), (L, y, z)], 60 + i)
    else:
        barbed(S, hanging(S, 1, r.uniform(0.08, 0.22)), 50 + i)
    for n, (x0, x1, z, high) in enumerate(plants):
        weeds(S, x0, x1, z, high, i * 5 + n, 0.05 * (-1) ** n)


def torn(S):
    """Cut from top to bottom and rolled back to both posts by whoever came for the pumps."""
    S.piece("torn")
    post(S, -0.05, 0.04)
    def ragged(right):
        def f(c):
            far = c.u if right else c.w - c.u                      # distance from the cut edge
            return far > 0.03 + 0.09 * c.n(0.06, 131 + right, 2)
        return f
    # plan of each remnant from its post to the cut edge: along, out; the roll is loose at the top and tight at the foot
    for right in (0, 1):
        plan = [(0, 0), (0.17, 0.01), (0.31, 0.03), (0.39, 0.11), (0.34, 0.21), (0.22, 0.22), (0.17, 0.14)]
        g = []
        for q in range(6):
            y, row = q / 5, []
            for k, (a, z) in enumerate(plan):
                t = k / 6
                a = a * (1 - 0.12 * np.sin(y * 5 + right * 2) * t)
                sink = (0.30 if right else 0.16) * t ** 1.5 * (1 - y) ** 1.5
                row.append((L - a if right else a, (H - 0.03) * (1 - y) + 0.012 - sink, z + 0.03 * t * np.sin(q * 1.7 + right)))
            g.append(row[::-1] if right else row)
        sheet(S, g, 8 + right, cut=ragged(right), roots=((0.62, 0.7, 3),) if right else ((0.10, 0.9, 3),))
    barbed(S, hanging(S, 0, 0.09), 48)
    y, z = H + WIRES[1][0], WIRES[1][1]
    barbed(S, [(0, y, z), (0.18, y - 0.14, z + 0.06), (0.27, y - 0.55, z + 0.14), (0.24, y - 1.05, z + 0.17), (0.33, y - 1.45, z + 0.20)], 58)
    barbed(S, [(2.24, y - 0.95, z + 0.16), (2.22, y - 0.50, z + 0.13), (2.32, y - 0.12, z + 0.05), (L, y, z)], 68)
    weeds(S, -0.12, 0.36, 0.13, 0.50, 41)
    weeds(S, 2.16, 2.62, 0.12, 0.62, 42)


def leaf(S, name, W, drop, bent, own, roots):
    """A gate leaf of pipe and mesh, hinge at x = 0. drop: how far its free end has sunk."""
    S.piece(name)
    top, a = 1.80, 0.11
    o = dict(paint=GREEN, amount=0.78 + bent * 0.5, bump=0.002, dens=0.9, caps=False, decal=aged)
    y = lambda x, h: h - drop * (x - a) / (W - a)
    S.tube([(a, y(a, 0.19), 0), (a, top, 0), (W * 0.55, y(W * 0.55, top) - bent * 0.3, 0.02), (W, y(W, top), bent), (W, y(W, 0.19), bent), (W * 0.5, y(W * 0.5, 0.18), 0), (a, y(a, 0.19), 0)], 0.024, 6, "metal", **o)
    S.tube([(a, 0.25, 0), (W * 0.5, y(W * 0.5, 0.95), bent * 0.6), (W, y(W, top - 0.1), bent)], 0.016, 5, "metal", **o)
    S.tube([(W * 0.5, y(W * 0.5, 0.19), bent * 0.2), (W * 0.51, y(W * 0.51, top), 0.02)], 0.016, 5, "metal", **o)
    for h in (0.45, 1.50):                                         # hinge straps to the post
        S.box((a / 2 + 0.01, h, 0), (a, 0.045, 0.03), "metal", amount=0.9, dens=1.0, skip="-x+x", decal=aged)
    g = [[(a + (W - a) * k / 7, y(a + (W - a) * k / 7, top) - (top - 0.2) * i / 5, 0.012 + (0.05 + bent) * np.sin(np.pi * k / 7) * np.sin(np.pi * i / 5) + bent * (k / 7) ** 2) for k in range(8)] for i in range(6)]
    sheet(S, g, own, roots=roots)


def mesh_fence(S):
    #        sag, belly, the post's lean (along, out), creepers (x, height, stems), weeds (x0, x1, z, height)
    span(S, 0, 0.09, 0.07, (0.02, -0.02), plants=((0.15, 1.05, 0.05, 0.55),))
    span(S, 1, 0.26, -0.10, (-0.07, 0.05), roots=((0.35, 1.35, 6), (0.75, 1.0, 5), (1.2, 0.6, 4)), plants=((1.3, 2.35, 0.06, 0.45),))
    span(S, 2, 0.36, 0.16, (0.04, 0.09), roots=((1.9, 0.55, 4),), snapped=True)
    span(S, 3, 0.14, 0.08, (0.09, -0.03), plants=((1.55, 2.40, 0.07, 0.70),), patch=(0.62, 0.05, 0.78, 0.58))
    span(S, 4, 0.20, -0.07, (-0.03, -0.06), roots=((2.05, 1.75, 8), (1.6, 0.9, 5), (2.35, 1.2, 4)), plants=((0.4, 1.3, -0.12, 0.40),))
    span(S, 5, 0.12, 0.13, (0.05, 0.02), roots=((0.9, 0.45, 5), (1.5, 0.35, 5)), plants=((-0.1, 0.8, 0.09, 0.75), (1.5, 2.3, -0.14, 0.5)))
    torn(S)
    leaf(S, "leafa", 2.34, 0.05, 0.04, 11, ())
    leaf(S, "leafb", 2.34, 0.32, 0.14, 12, ((1.5, 0.7, 5), (2.0, 0.95, 5)))
    weeds(S, 1.25, 2.30, 0.10, 0.50, 44)
    S.piece("gatepost")                                            # thick enough to swallow the concrete post it may stand on
    S.tube([(0, -0.1, 0), (0.01, 1.2, 0.005), (0.02, 2.22, -0.01), (0.02, 2.27, -0.01)], [0.09, 0.09, 0.09, 0.05], 8, "metal", paint=GREEN, amount=0.82, bump=0.003, dens=1.1, decal=aged)
