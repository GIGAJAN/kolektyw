"""Paint shared by depot 6's real-shaped props (#808, taken out of the garage cars' paint): rust runs, scrapes, dirt, dirty
glass, steel and rubber. Nothing here knows any one object: its sizes come in as arguments from the set's own paint file.

c is the kit's face context (cellar_props_kit.Ctx); x, y, z are metres on the object, y up from the floor it stands on.
Colours: palette names only.
"""
import numpy as np
import cellar_props_kit as kit
from cellar_props_kit import mix, ramp, ss


def seg(x, y, pts):
    """Distance to a line of points."""
    d = np.full(x.shape, 9.0)
    for (ax, ay), (bx, by) in zip(pts, pts[1:]):
        vx, vy = bx - ax, by - ay
        t = np.clip(((x - ax) * vx + (y - ay) * vy) / max(vx * vx + vy * vy, 1e-9), 0, 1)
        d = np.minimum(d, np.hypot(x - ax - t * vx, y - ay - t * vy))
    return d


def runs(bare, length_px, keep):
    """Rust that runs down the picture from every bare spot."""
    run = np.zeros_like(bare)
    k = np.exp(-1.0 / length_px) * keep
    for y in range(1, bare.shape[0]):
        run[y] = np.maximum(run[y - 1], bare[y - 1]) * k[y]
    return run


def scrapes(c, rgb, y, z, ys, zs, lengths, count, seed):
    """Thin, slightly slanting scratches: each starts in the ys x zs window and runs toward +z."""
    r = np.random.default_rng(seed)
    for _ in range(count):
        y0, z0, n = r.uniform(*ys), r.uniform(*zs), r.uniform(*lengths)
        d = np.abs(y - y0 - 0.06 * (z - z0))
        rgb = mix(rgb, "LEAD_GREY", (d < 0.004) * (z > z0) * (z < z0 + n) * (c.fine > 0.3) * 0.9)
    return rgb


def dirt(c, rgb, y, z, up, tag="", dust=1.0, splash=(0.40, 0.24), wheels=(), thrown_on=()):
    """Dust lies where it can lie, mud comes up from the floor, and everything turned from the sky is a bit darker.

    splash = (height where the mud ends, height below which it is full). wheels = z of each wheel; faces whose tag is in
    thrown_on get the mud flung from them. No wheels, no thrown mud.
    """
    m = c.n(0.14, 105, 3)
    rgb = rgb * (0.70 + 0.30 * np.clip(0.55 + 0.6 * c.N[..., 1], 0, 1))[..., None]
    lie = ss(0.45, 0.95, up) * (0.35 + 0.65 * (c.fine < 0.15 + 0.75 * m)) * dust          # a film of grains, not patches
    rgb = mix(rgb, ramp(0.5 + 0.8 * (c.n(0.05, 106, 2) - 0.5) + 0.3 * (c.fine - 0.5), ["DIRT", "MORTAR_GREY", "MORTAR_GREY"]), lie * 0.5)
    low = ss(splash[0], splash[1], y - 0.20 * (m - 0.45))
    rgb = mix(rgb, ramp(0.5 + 0.9 * (c.n(0.06, 107, 3) - 0.5) + 0.3 * (c.fine - 0.5), ["MUD", "CINDER", "DIRT"]), low * 0.62)
    if wheels and tag in thrown_on:
        thrown = 0.0
        for q in wheels:                                           # flung backwards from each wheel
            thrown = np.maximum(thrown, ss(0.62, 0.3, np.hypot((z - q + 0.12) * 0.8, y - 0.2)))
        rgb = mix(rgb, "MUD", thrown * (c.n(0.022, 108, 2) > 0.60) * 0.6)
    return rgb


def glass(c, x=None, y=None, z=None, behind=None, wipe=None, **_):
    """A dirty pane you can nearly see through: dark behind, film thick at the edges and top, drips, some cracked.

    behind(rgb) -> rgb paints what shows through, before the film. wipe(film) -> film thins the film before it is laid on.
    """
    t = 0.40 + 0.5 * (c.n(0.2, 51, 2) - 0.5) + 0.14 * (c.fine - 0.5)
    rgb = ramp(t, ["COAL", "GUARD_BOOTS", "TAR"])
    if behind:
        rgb = behind(rgb)
    e = np.minimum(np.minimum(c.u, c.w - c.u), np.minimum(c.v, c.h - c.v) * 1.0)
    film = ss(0.42, 0.72, c.n(0.13, 52, 3) + 0.55 * ss(0.09, 0.0, e) + 0.25 * ss(c.h * 0.4, c.h, c.v))
    if wipe:
        film = wipe(film)
    rgb = mix(rgb, ramp(0.5 + c.n(0.05, 53, 2) - 0.5 + 0.3 * (c.fine - 0.5), ["GLASS_DIRTY", "CINDER", "LEAD_GREY"]), film * 0.72)
    drip = ss(0.62, 0.75, c.n((0.018, 0.6, 0.018), 54, 2)) * film
    rgb = mix(rgb, "SILICATE_DARK", drip * 0.35)
    if (c.seed % 3) == 0:                                          # a crack from the corner
        r = np.random.default_rng(c.seed)
        lines = []
        for _ in range(5):
            p, a = np.array([c.w * 0.86, c.h * 0.85]), r.uniform(3.3, 4.5)
            ln = [tuple(p)]
            for _ in range(5):
                a += r.normal(0, 0.16)
                p = p + 0.07 * np.array([np.cos(a), np.sin(a)])
                ln.append(tuple(p))
            lines.append(ln)
        rgb = mix(rgb, "SILICATE_LIGHT", c.strokes(lines, 0.006) * 0.75)
    return mix(rgb, "COAL", ss(0.012, 0.004, e) * 0.8)


def steel(c, x, y, z, bare=False, lift=0, **_):
    """Painted steel gone grey, or (bare) rusty metal with black spots; dirtied. lift raises it out of the floor mud."""
    if bare:
        rgb = kit.metal(c, amount=0.8)
        rgb = mix(rgb, "COAL", ss(0.6, 0.75, c.n(0.06, 76, 3)) * 0.6)
    else:
        rgb = kit.metal(c, paint=("SILICATE_DARK", "LEAD_GREY"), amount=0.52, chips=0.25)
    return dirt(c, rgb, y + lift, z, np.clip(c.N[..., 1], 0, 1), dust=0.7)


def rubber(c, x, y, z, **_):
    return ramp(0.4 + 0.5 * (c.n(0.05, 77, 2) - 0.5) + 0.25 * (c.fine - 0.5), ["COAL", "GUARD_BOOTS", "TAR", "CINDER"])
