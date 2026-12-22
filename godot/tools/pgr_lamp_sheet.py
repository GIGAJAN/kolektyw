"""The picture for scripts/outdoor/lamp_post.gd (#854): materials/pgr/lamp_post.png, 128 x 512 px. Layout (the script knows it):
x 0..95 = the four sides of a cast concrete post, 24 px each, 64 px per metre up to 8 m (foot at the bottom); x 96..127, from the top down:
rusty painted steel (0..255), the lid of the lamp head (256..383), its glass (384..511). Any post height and arm uses the same picture."""
import numpy as np
from cellar_props_kit import mix, ramp, ss
from pgr_wall import GREY, Pic


def sheet(cfg):
    p = Pic(128, 512, 64, 0.0, 8.0, cfg["seed"] + 9)
    X, Y, f = p.X, p.Y, p.fine - 0.5
    side = np.floor(X / 0.375)
    u = np.mod(X, 0.375)
    t = 0.56 + 0.07 * p.photo("hall_cast_base", size_m=4.0) + 0.40 * (p.n(0.30, 0.8, seed=1) - 0.5) + 0.12 * f - 0.06 * (side - 1.5) * 0.5
    rgb = ramp(t, GREY)
    cx = {0: 0.10, 1: 0.27, 2: 0.16, 3: 0.24}
    for s, x0 in cx.items():                                             # the corner has burst off the bars: rust runs down from there
        for k, (y0, L) in enumerate(((1.2 + s * 0.55, 0.45), (3.9 - s * 0.3, 0.30))):
            on = side == s
            e = np.minimum(u, 0.375 - u) if s % 2 else np.abs(u - x0)
            hole = on & (np.hypot(e / 0.07, (Y - y0) / L) + 0.6 * (p.n(0.10, seed=5 + k) - 0.5) < 0.8)
            rgb = np.where(hole[..., None], ramp(0.4 + f, ["SOOT", "CINDER", "CONCRETE_DARK"]), rgb)
            rgb = mix(rgb, ramp(p.fine, ["RUST", "RUST_BRIGHT"]), hole & (e < 0.022))
            run = on * ss(0.055, 0.0, np.abs(e + 0.03 * (p.n(0.05, 0.6, seed=7) - 0.5))) * (Y < y0) * ss(y0 - L - 0.9, y0 - L, Y)
            rgb = mix(rgb, "RUST", (run + 0.4 * f > 0.35) * 0.6)
    crack = p.lines([p.crack((0.375 * s + 0.12, 0.2), (0.375 * s + 0.22, 6.5), 0.10, 0.12, 20 + s) for s in range(4)], 0.014)
    rgb = mix(rgb, "COAL", crack * 0.8)
    wet = p.photo("wall_masks", 1, 1.7)
    rgb = mix(rgb, "TAR", ((ss(0.5, 0.85, wet) + 0.3 * f) > 0.5) * 0.45)
    foot = ss(1.1, 0.15, Y + 0.9 * (p.n(0.2, seed=8) - 0.5))
    rgb = mix(rgb, ramp(p.n(0.08, seed=9), ["GRASS_DARK", "MOSS", "MOSS_LIGHT"]), (foot + 0.5 * f > 0.55) * 0.5)
    rgb = mix(rgb, "MUD", (ss(0.55, 0.05, Y) + 0.7 * (p.n(0.05, seed=10) - 0.5) > 0.5) * 0.85)
    lime = (Y < 1.35 + 0.05 * (p.n(0.1, seed=11) - 0.5)) & (Y > 0.35)          # whitewashed foot, so drivers see it
    rgb = mix(rgb, "WHITEWASH_LIGHT", lime * ss(0.62, 0.48, p.n(0.10, 0.14, seed=12) + 0.2 * f) * 0.75)
    yb, xs = (8.0 - Y) * 64, X * 64
    st = xs >= 96
    skin = ramp(0.5 + 0.6 * (p.n(0.10, seed=13) - 0.5) + 0.2 * f, ["SOOT", "STEEL_DARK", "LEAD_GREY", "FENCE_GREY"])
    rusty = ramp(0.5 + 0.6 * (p.n(0.07, seed=14) - 0.5) + 0.3 * f, ["SOOT", "RUST", "OXIDE_RED", "RUST_BRIGHT"])
    m = p.n(0.13, seed=15) + 0.2 * f
    rgb = np.where((st & (yb < 256))[..., None], np.where((m > 0.45)[..., None], rusty, skin), rgb)
    lid = np.where((m > 0.60)[..., None], rusty, ramp(0.55 + 0.5 * (p.n(0.12, seed=16) - 0.5) + 0.2 * f, ["CINDER", "CONCRETE_DARK", "SILICATE_DARK", "FENCE_GREY"]))
    rgb = np.where((st & (yb >= 256) & (yb < 384))[..., None], lid, rgb)
    gl = ramp(0.62 + 0.9 * (p.n(0.09, seed=17) - 0.5) + 0.25 * f, ["BRICK_LIGHT", "SAFETY_YELLOW_FADED", "PAPER", "TEXT_PAPER"])
    rgb = np.where((st & (yb >= 384))[..., None], gl, rgb)
    p.rgb = rgb
    return p.done()
