"""The three garage cars of depot 6 (#801), baked by bake_depot_props.py. PLACEHOLDER shapes: a hull that shows the
pipeline works, not the final design.

Each car: x 0..1.6 (width), y up, z 0..3.4 (boot at the back wall, bonnet out of the garage door). It must stay inside that
box: the game keeps one box collider of exactly this size.
"""

PAINTS = {"car_a": ("PAINT_GREEN_FADED", "OIL_GREEN_DARK"), "car_b": ("RUST_BRIGHT", "OXIDE_RED"), "car_c": ("SILICATE_LIGHT", "SILICATE_DARK")}


def _loft(S, stations, part):
    """A closed hull through cross-sections (z, x_left, x_right, y_bottom, y_top), back to front."""
    def q(tl, tr, br, bl):
        S.quad(tl, tr, br, bl, "metal", hard="", part=part)
    for (z0, l0, r0, b0, t0), (z1, l1, r1, b1, t1) in zip(stations, stations[1:]):
        q((l0, t0, z0), (r0, t0, z0), (r1, t1, z1), (l1, t1, z1))        # top
        q((l1, b1, z1), (r1, b1, z1), (r0, b0, z0), (l0, b0, z0))        # underside
        q((r1, t1, z1), (r0, t0, z0), (r0, b0, z0), (r1, b1, z1))        # +x side
        q((l0, t0, z0), (l1, t1, z1), (l1, b1, z1), (l0, b0, z0))        # -x side
    z, l, r, b, t = stations[0]
    q((r, t, z), (l, t, z), (l, b, z), (r, b, z))                        # back end
    z, l, r, b, t = stations[-1]
    q((l, t, z), (r, t, z), (r, b, z), (l, b, z))                        # front end


def _cabin(S, paint):
    """Narrower than the body, leaning in: windscreen, rear window, side windows laid just proud of the paint."""
    y0, y1 = 0.83, 1.38
    lo = [(0.12, y0, 0.85), (1.48, y0, 0.85), (1.48, y0, 2.4), (0.12, y0, 2.4)]      # back-left, back-right, front-right, front-left
    hi = [(0.24, y1, 1.12), (1.36, y1, 1.12), (1.36, y1, 1.98), (0.24, y1, 1.98)]
    part = S.quad(hi[0], hi[1], hi[2], hi[3], "metal", paint=paint, amount=0.5)      # roof
    faces = [(1, 0, 0, 1), (3, 2, 2, 3), (2, 1, 1, 2), (0, 3, 3, 0)]                 # back, front, +x, -x
    for a, b, c, d in faces:
        tl, tr, br, bl = hi[a], hi[b], lo[c], lo[d]
        S.quad(tl, tr, br, bl, "metal", hard="", part=part)

        def at(u, v):                                                                 # a point on this face
            top = [p + (q - p) * u for p, q in zip(tl, tr)]
            bot = [p + (q - p) * u for p, q in zip(bl, br)]
            return [p + (q - p) * v for p, q in zip(top, bot)]
        mid = [(p + q + r + s) / 4 for p, q, r, s in zip(tl, tr, br, bl)]
        out = (1 if mid[0] > 0.8 else -1, 0, 0) if abs(mid[0] - 0.8) > 0.3 else (0, 0, 1 if mid[2] > 1.6 else -1)
        pane = [tuple(x + 0.006 * o for x, o in zip(at(u, v), out)) for u, v in ((0.09, 0.14), (0.91, 0.14), (0.91, 0.82), (0.09, 0.82))]
        S.quad(*pane, "stuff", names="TAR COAL CAB_GLASS GLASS_DIRTY")


def _wheel(S, x, z):
    S.tube([(x, 0.3, z), (x + 0.2, 0.3, z)], [0.3, 0.3], 10, "stuff", names="COAL TAR SOOT", capmat=("stuff", {"names": "TAR CINDER LEAD_GREY"}))


def car(S, name, missing):
    """missing: (x side, z) of the wheel that is gone, its corner on a brick."""
    S.piece(name)
    paint = PAINTS[name]
    stations = [(0.04, 0.14, 1.46, 0.36, 0.68), (0.2, 0.1, 1.5, 0.3, 0.74), (0.85, 0.08, 1.52, 0.3, 0.85),
                (2.4, 0.08, 1.52, 0.3, 0.84), (3.15, 0.1, 1.5, 0.3, 0.7), (3.34, 0.18, 1.42, 0.36, 0.6)]
    _loft(S, stations, S._part("metal", {"paint": paint, "amount": 0.5}))
    _cabin(S, paint)
    for z in (0.62, 2.72):
        for x in (0.0, 1.4):
            if (x, z) == missing:
                S.box((x + 0.2 if x < 0.8 else x, 0.15, z), (0.14, 0.3, 0.26), "brick")
            else:
                _wheel(S, x, z)
    S.box((0.8, 0.43, 3.36), (1.3, 0.13, 0.07), "metal", amount=0.8)      # bumpers
    S.box((0.8, 0.43, 0.045), (1.3, 0.13, 0.07), "metal", amount=0.8)


def cars(S):
    car(S, "car_a", None)
    car(S, "car_b", (1.4, 2.72))
    car(S, "car_c", None)
