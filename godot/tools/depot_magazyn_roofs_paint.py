"""Paint for the roofs of depot 6's warehouse (`sklad2`, #1272; shapes: depot_magazyn_roofs_shapes.py): the tar paper of the other flat roofs
(depot_works_roofs_paint.py) under the coal smoke that lies on this house's bricks, and the black hem folded over the eave.
Registered under names of its own (mag_*), so no other roof changes. Colours: palette names only.
"""
import numpy as np
import cellar_props_kit as kit
import depot_works_roofs_paint as R
from cellar_props_kit import mix, ramp

NOWHERE = (-900.0, -900.0, 1.0, 1.0, 0.0)                          # no chimney stands close enough to draw one tongue of soot


def tar(c, box, rim, butt, drift, **o):
    """Old paper, darker than the power station's. rim = the shaft's foot [u0, u1, z0, z1] in the picture: bitumen and wet round it."""
    P = c.P + np.array(drift)                                      # the stains by the place on the map: no two roofs of the house alike
    kept = {}

    def noise(cell, seed=0, octaves=2):
        key = (cell, seed, octaves)
        if key not in kept:
            kept[key] = kit.n3(P, cell, seed, octaves)
        return kept[key]
    c.n = noise
    rgb = R.tar(c, box, soot=NOWHERE, **o)
    smut = 0.7 * c.n(3.1, 1301, 3) + 0.3 * c.n(0.45, 1302, 3) + 0.06 * (c.fine - 0.5)
    rgb = mix(rgb, "TAR", np.full(c.u.shape, 0.46)) * 0.84
    rgb = mix(rgb, "SOOT", (smut > 0.50) * 0.30 + (smut > 0.60) * 0.18)
    u, z = c.u, box[3] - c.v - box[2]
    feet = []
    if rim:
        feet.append(np.hypot(np.maximum(np.maximum(rim[0] - u, u - rim[1]), 0), np.maximum(np.maximum(rim[2] - z, z - rim[3]), 0)))
    if butt:
        feet.append(u)
    for d in feet:
        rag = 0.9 * (c.n(0.5, 1303, 3) - 0.5) + 0.3 * (c.n(0.12, 1304, 2) - 0.5)
        rgb = mix(rgb, "COAL", (d + rag < 0.42) * 0.55)
        rgb = mix(rgb, "MORTAR_DARK", ((d + rag > 0.60) & (d + rag < 0.68)) * (c.fine > 0.3) * 0.35)
        rgb = mix(rgb, ramp(c.fine, ["GRASS_DARK", "MOSS"]), (c.n(0.19, 1305, 3) - 0.22 * np.clip(d, 0, 3) > 0.50) * (c.fine > 0.2) * 0.7)
    return rgb


def fold(c, **_):
    """The hem: bitumen gone dull, pale where it cracked along the edge, lengths lapped every metre or so, moss on top."""
    k = 0.6 * c.n((0.9, 0.3, 0.9), 1311, 3) + 0.4 * c.n(0.11, 1312, 2)
    rgb = R.photo("roof_tar", np.where(k > 0.60, 0, 2), c.u * R.PPM + 31, c.v * R.PPM + 17)
    rgb = mix(rgb, "TAR", 0.25 + (k < 0.52) * 0.35)
    rgb = mix(rgb, "MORTAR_DARK", (c.n((0.35, 0.05, 0.35), 1313, 2) > 0.68) * 0.5)
    rgb = mix(rgb, "MORTAR_GREY", (c.edge < 0.03) * (c.n(0.2, 1314, 2) > 0.60) * 0.35)
    along = c.P[..., 0] + c.P[..., 2]
    rgb = mix(rgb, "COAL", (((along + 0.03 * np.sin(c.v * 40)) % 1.17) < 0.03) * 0.8)
    if c.N[..., 1].mean() > 0.5:
        rgb = mix(rgb, ramp(c.fine, ["GRASS_DARK", "MOSS"]), (c.n(0.2, 1315, 3) > 0.66) * 0.5)
    return rgb


R.TAGS.update(mag_tar=tar, mag_fold=fold)
