# Writes the echo boxes (#975) and the open doorways and gates (#967 stage 4) into godot/data/acoustics.json
# "GODOT" -> "rooms" and "openings", from the places' own layout data.
# Run again after a layout moves:  python godot/tools/gen_echo_rooms.py
# Only those two blocks are rewritten; the rest of the file is left byte for byte.
import json
import re
from pathlib import Path

DATA = Path(__file__).resolve().parent.parent / "data"


def load(rel):
    return json.loads((DATA / rel).read_text(encoding="utf-8"))


def box(bid, preset, x0, x1, z0, z1, y0, y1):
    n = lambda v: round(float(v), 2)
    return {"id": bid, "preset": preset, "a": [n(x0), n(z0)], "b": [n(x1), n(z1)], "y": [n(y0), n(y1)]}


def cellar():
    out = []
    for r in load("cellar/layout.json")["rooms"]:
        preset = "corridor" if r["id"] == "corridor" else "small"
        out.append(box(r["id"], preset, r["a"][0], r["b"][0], r["a"][1], r["b"][1], r["floorY"] - 0.2, r["floorY"] + r["height"] + 0.2))
    return out


# Buildings you can stand in -> preset. Height comes from shells.json.
BUILDINGS = {
    "halaWag": "hall", "halaLok": "hall", "lakiernia": "hall", "warsztaty": "hall", "kuznia": "hall", "odlewnia": "hall",
    "lokomotywownia": "hall", "magazyn": "hall",
    "zaplecze": "hall", "socjal": "small", "przybudowka": "corridor",
    "bar": "small", "sprez": "small", "portiernia": "small", "pompownia": "small", "budkaWag": "small", "wezel": "small", "suw": "hall",
    "budka": "small", "nastawnia": "small", "biuro": "small", "garMur": "small",
    "g1_*": "small", "g2_*": "small", "g2b_*": "small",
}


def depot():
    shells = load("depot6/shells.json")
    heights, default_h = shells["height"], float(shells["heightDefault"])
    items = []
    for path in ["depot6/buildings.json"] + sorted(str(p.relative_to(DATA)) for p in DATA.glob("depot6/halls/*/buildings.json")):
        items += [i for i in load(path)["ITEMS"] if "rect" in i]
    out = []
    for i in items:
        iid = i["id"]
        key = iid if iid in BUILDINGS else re.sub(r"_\d+$", "_*", iid)
        if key not in BUILDINGS:
            continue
        r = i["rect"]
        h = float(heights.get(iid, heights.get(key, default_h)))
        if iid == "przybudowka":  # the annex rooms (#945) first: the first box that holds a point wins
            for room in load("depot6/halls/warsztaty/buildings.json")["ANNEX"]["rooms"]:
                preset = "corridor" if room["id"] == "ogrzewanie" else "small"  # the long boiler room rings more
                out.append(box("annex_" + room["id"], preset, room["x"][0], room["x"][1], r["z0"], r["z1"], -0.5, h + 1.0))
        out.append(box(iid, BUILDINGS[key], r["x0"], r["x1"], r["z0"], r["z1"], -0.5, h + 1.0))
    # the new works buildings (#1163): the open small rooms first (the first box that holds a point wins), then each part of the building
    for b in load("depot6/works.json")["BUILDINGS"]:
        for r in b["rooms"]:
            if r["kind"] == "ordinary" and not r.get("closed"):
                x0, x1, z0, z1 = r["rect"]
                out.append(box(r["id"], "small", x0, x1, z0, z1, r["y"][0] - 0.3, r["y"][1] + 0.1))
        rects = b.get("rects", [b.get("rect")])
        for n, q in enumerate(rects):
            h = b.get("heights", [b["h"]])[n]
            out.append(box(b["id"] + ("_%d" % n if len(rects) > 1 else ""), "hall" if h > 5 and b["id"] not in ("nastElek", "dyspoz") else "small", q[0], q[1], q[2], q[3], -0.5, h + 1.0))
    # the back rooms under the antresola are low and tight; above them it is open to the halls
    z = next(i for i in items if i["id"] == "zaplecze")["rect"]
    out.append(box("zapleczeRooms", "small", z["x0"], z["x1"], z["z0"], z["z1"], -0.5, float(shells["innerH"])))

    office = load("depot6/office.json")
    for r in office["rooms"]:
        x0, x1, z0, z1 = r["rect"]
        for floor, y in enumerate([0.0, 3.3, 6.6]):
            preset = "corridor" if r["id"] == "corridor" else "small"
            out.append(box("office_%s_%d" % (r["id"], floor), preset, x0, x1, z0, z1, y - 0.3, y + 3.0))
    for g in office["gatehouses"]:
        x0, x1, z0, z1 = g["rect"]
        out.append(box(g["id"], "small", x0, x1, z0, z1, -0.5, 3.2))

    strip = load("depot6/halls/warsztaty/buildings.json")["STRIP"]
    for n, floor in enumerate(strip["floors"]):
        for r in floor["rooms"]:
            out.append(box("strip%d_%s" % (n, r["id"]), "small", r["x"][0], r["x"][1], 88.2, 95.2, floor["h0"] - 0.2, floor["h1"] - 0.2))

    levels = load("depot6/levels.json")
    pit_depth = float(shells["levels"]["pit"]["depth"])
    for t in load("depot6/tracks.json")["TRACKS"]:
        if "pit" in t:
            p, zz = t["pit"], t["pts"][0]["z"]
            out.append(box("pit_" + t["id"], "small", p["x0"], p["x1"], zz - p["half"], zz + p["half"], -pit_depth - 0.2, 0.6))
    for t in levels["UNDER"]["tunnels"]:
        r = t["rect"]
        out.append(box(t["id"], "corridor", r["x0"], r["x1"], r["z0"], r["z1"], -t["depth"] - 0.3, 0.6))
    for t in levels["UNDER"].get("cellars", []):
        r = t["rect"]
        out.append(box(t["id"], "small", r["x0"], r["x1"], r["z0"], r["z1"], -t["depth"] - 0.3, -0.2))
    under = load("depot6/works_tunnel.json")
    for t in under["rooms"] + under["niches"]:
        out.append(box(t["id"], t["preset"], *t["rect"], -under["depth"] - 0.3, -0.2))
    for s in levels["UNDER"]["stairs"]:
        r = s["rect"]
        out.append(box(s["id"], "corridor", r["x0"], r["x1"], r["z0"], r["z1"], -3.0, 0.6))

    # yard between the buildings: inside the works fences; everything outside is open ground (the place's default)
    fences = {f["id"]: f for f in load("depot6/areas.json")["FENCES"]}
    for bid, fid in [("yardWorks", "works"), ("yardStore", "yard")]:
        pts = fences[fid]["pts"]
        xs, zs = [q[0] for q in pts], [q[1] for q in pts]
        out.append(box(bid, "yard", min(xs), max(xs), min(zs), max(zs), -2.0, 30.0))
    out.append(box("yardGarages", "yard", 27, 98, 55, 80, -2.0, 30.0))
    return out


def opening(oid, x, y, z, through_x):
    return {"id": oid, "at": [round(float(x), 2), round(float(y), 2), round(float(z), 2)], "n": [1, 0] if through_x else [0, 1]}


def cellar_openings():
    # every lintel of the layout is the top of a doorway without a working door
    out = []
    for s in load("cellar/layout.json")["solids"]:
        if "lintel" in s["id"]:
            a, b = s["a"], s["b"]
            out.append(opening(s["id"], (a[0] + b[0]) / 2, a[1] - 0.8, (a[2] + b[2]) / 2, b[0] - a[0] < b[2] - a[2]))
    return out


def depot_openings():
    # the gates of the halls stand open (person-sized gaps get a working door, found in the game)
    out = []
    for path in ["depot6/buildings.json"] + sorted(str(p.relative_to(DATA)) for p in DATA.glob("depot6/halls/*/buildings.json")):
        for i in load(path)["ITEMS"]:
            for n, d in enumerate(i.get("doors", [])):
                if len(d) > 4 and d[4] == "gate":
                    out.append(opening("%s_%d" % (i["id"], n), (d[0] + d[2]) / 2, 1.4, (d[1] + d[3]) / 2, d[0] == d[2]))
    for b in load("depot6/works.json")["BUILDINGS"]:  # the new works buildings: only the gates that stand open
        for w in b["walls"]:
            for g in w.get("openings", []):
                if g["kind"] == "gate" and g.get("state") != "shut":
                    at = (w["c"], g["at"]) if w["side"] in "WE" else (g["at"], w["c"])
                    out.append(opening("%s_%s%s" % (b["id"], w["side"], g["at"]), at[0], g["y"] + 1.4, at[1], w["side"] in "WE"))
    return out


def block(name, places):
    lines = ['    "%s": {' % name]
    for n, (place, items) in enumerate(places.items()):
        lines.append('      "%s": [' % place)
        lines.append(",\n".join("        " + json.dumps(b) for b in items))
        lines.append("      ]" + ("," if n < len(places) - 1 else ""))
    lines.append("    }")
    return "\n".join(lines)


def main():
    rooms = {"cellar": cellar(), "depot": depot()}
    openings = {"cellar": cellar_openings(), "depot": depot_openings()}
    path = DATA / "acoustics.json"
    text = path.read_bytes().decode("utf-8")
    nl = "\r\n" if "\r\n" in text else "\n"
    for name, places in [("rooms", rooms), ("openings", openings)]:
        start = text.index('    "%s": {' % name)
        end = text.index(nl + "    }", start) + len(nl + "    }")
        text = text[:start] + block(name, places).replace("\n", nl) + text[end:]
    path.write_bytes(text.encode("utf-8"))
    print({k: len(v) for k, v in rooms.items()}, {k: len(v) for k, v in openings.items()})


if __name__ == "__main__":
    main()
