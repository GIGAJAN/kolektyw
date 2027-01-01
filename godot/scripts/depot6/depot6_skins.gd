# Depot 6 building skins (#804): a building whose outside is one baked shape (Depot6Shapes, tools/bake_depot_props.py) instead of
# flat boxes: windows set back in the wall, an uneven roof line, a porch. Numbers: shells.json "skins", by building id:
#   set, piece  the baked shape; its origin is the corner x0, z0 of the building's rectangle, x and z run like the map's.
#               set "" = no shape yet: the old walls stay and the porch is drawn as plain boxes.
#   depth       how much of the wall's thickness (from the outside) belongs to the shape. The rest stays the old box, so the
#               rooms look the same and no light gets through behind a window.
#   only        optional: just these walls, [[side W | E | S | N, its line (m)], ...], as in lamps.json (#1018). Every other wall of the
#               building stays the old box, corners included. No list = the shape is the whole outside. Works buildings only (#1177): where two
#               walls stand on one line (a tall hall and its low annex) also [side, line, from, to] = only the one whose middle lies between these.
#   at          optional: where the shape's origin stands, [x, y, z] in map metres, instead of the corner. A shape's points lie
#               within 16 m of its origin (the .bin's numbers go no further), so a high or far wall needs its own.
#   out         optional: which way the shape's front (+z) looks: N (as modelled, the default) | S | W | E.
#   from        optional, works buildings only (#1175): the shape begins this high (m); below it a lower house stands against the wall,
#               which stays a whole box there.
#   cover       optional, works buildings only (#1175): [along0, along1, y0, y1] in map metres, a part of the wall a lower house stands against:
#               no shape there, the wall stays a whole box.
#   hole        optional: a door cut out of a wall along x, [x0, x1, y0, y1] in map metres (#1165). The strip behind it: "windows".
#   pieces      optional: several shapes, [{set, piece, only, at, out}, ...], one per wall, instead of the one above.
#   porch       boxes [x0, x1, y0, y1, z0, z1] in map metres, colliders. The shape itself is look only.
# The wall colliders never change. Doors, junk at the wall foot and lamps keep working from the same records.
class_name Depot6Skins
extends RefCounted

const LAP := 0.2  # m, see laps(); half of it deep, less than the shapes' missing bricks leave free
const OUT := {"N": Vector2(0, 1), "S": Vector2(0, -1), "W": Vector2(-1, 0), "E": Vector2(1, 0)}  # which way a shape's own +z looks on the map (x, z)

static func of(id: String, cfg: Dictionary) -> Dictionary:
	return (cfg.get("skins", {}) as Dictionary).get(id, {})

# The shapes of a building: its entry holds one, or several under "pieces" (one per wall, each with its own set, only, at, out).
static func pieces(k: Dictionary) -> Array:
	return (k.get("pieces", [k]) as Array).filter(func(p: Dictionary) -> bool: return String(p.get("set", "")) != "")

# Does this entry of an "only" list mean the wall? mid = the wall's middle along its line; who does not say gets every wall on the line.
static func _is(w: Array, side: String, c: float, mid: float) -> bool:
	return w[0] == side and absf(float(w[1]) - c) < 0.05 and (w.size() < 4 or is_nan(mid) or (mid > float(w[2]) and mid < float(w[3])))

# Is this wall (its side and its line) drawn by a shape?
static func drawn(id: String, cfg: Dictionary, side: String, c: float, mid := NAN) -> bool:
	return pieces(of(id, cfg)).any(func(p: Dictionary) -> bool:
		return not p.has("only") or (p["only"] as Array).any(func(w: Array) -> bool: return _is(w, side, c, mid)))

# How high up the shape of this wall begins; -INF when it has the whole wall.
static func from(id: String, cfg: Dictionary, side: String, c: float, mid := NAN) -> float:
	for p: Dictionary in pieces(of(id, cfg)):
		if p.has("from") and (p.get("only", []) as Array).any(func(w: Array) -> bool: return _is(w, side, c, mid)):
			return float(p["from"])
	return -INF

# The part of this wall that has no shape and stays a whole box, [along0, along1, y0, y1]; [] = none.
static func cover(id: String, cfg: Dictionary, side: String, c: float, mid := NAN) -> Array:
	for p: Dictionary in pieces(of(id, cfg)):
		if p.has("cover") and (p.get("only", []) as Array).any(func(w: Array) -> bool: return _is(w, side, c, mid)):
			return p["cover"]
	return []

# A wall over a lower roof of the same building, or against its neighbour, as if it were an outer wall of the taller part; other walls as they are.
static func as_outer(s: Dictionary) -> Dictionary:
	if s["kind"] != "step":
		return s
	var tall_first: bool = s["r"]["h"] >= s["other"]["h"]  # r is always the west / south rect of the pair
	var out := s.duplicate()
	out["side"] = ("E" if tall_first else "W") if s["axis"] == "z" else ("N" if tall_first else "S")
	out["r"] = s["r"] if tall_first else s["other"]
	return out

# Does this wall segment (any kind) give its outside to a shape? A wall over a lower roof only when a list names it.
static func cuts(s: Dictionary, cfg: Dictionary) -> bool:
	if s["kind"] == "shared":
		return false
	var f := as_outer(s)
	var id := String(f["r"]["id"])
	return drawn(id, cfg, f["side"], s["c"]) and (s["kind"] == "outer" or pieces(of(id, cfg)).all(func(p: Dictionary) -> bool: return p.has("only")))

# The part of an outer wall that stays a box: the inner strip, cut short at the building's outer corners (there its end would
# show in the face of the next wall, unless that one is still a whole box: then the strip runs on to it). Returns {a0, a1, c0, c1}.
static func inner(s: Dictionary, rects: Array, cfg: Dictionary) -> Dictionary:
	var id := String(s["r"]["id"])
	var depth := float(of(id, cfg)["depth"])
	var ends := ["W", "E"] if s["axis"] == "x" else ["S", "N"]  # the walls round its two corners
	var low: bool = s["side"] == "W" or s["side"] == "S"
	var c: float = s["c"]
	var t: float = s["T"]
	var into := c + 0.1 if low else c - 0.1  # a line just inside the wall face
	if s["kind"] == "step":  # such a wall stands across its line
		c += -t * 0.5 if low else t * 0.5
	var out := {"a0": s["a0"], "a1": s["a1"], "c0": c + depth if low else c - t, "c1": c + t if low else c - depth}
	if not _inside(s, float(s["a0"]) - 0.1, into, rects) and drawn(id, cfg, ends[0], s["a0"]):
		out["a0"] += depth
	if not _inside(s, float(s["a1"]) + 0.1, into, rects) and drawn(id, cfg, ends[1], s["a1"]):
		out["a1"] -= depth
	return out

# A wall over a lower roof runs on as an outer wall on the same line (foundry, over the furnace house). With a shape on both, their inner
# strips would touch at an edge only, a slit open to the night: the first strip laps a little behind the second one's shape, hidden
# in the wall (photo walls stop 2 cm short of their ends, so it starts before the joint). k = its inner() strip. Returns [[a0, a1, c0, c1], ...].
static func laps(s: Dictionary, k: Dictionary, segs: Array, cfg: Dictionary) -> Array:
	var out := []
	if s["kind"] != "step":
		return out
	var f := as_outer(s)
	var low: bool = f["side"] == "W" or f["side"] == "S"
	var c0: float = k["c1"] - LAP * 0.5 - 0.005 if low else k["c0"] + 0.005  # not in the plane of the strip itself
	for q: Dictionary in segs:
		# two walls over lower roofs meeting at a corner: the one along x reaches 10 cm behind the end of the other
		if q["kind"] == "step" and s["axis"] == "x" and q["axis"] == "z" and as_outer(q)["r"]["id"] == f["r"]["id"] and cuts(q, cfg) and float(q["base"]) < float(s["h"]) - 0.01:
			var meets := minf(absf(float(q["a0"]) - float(s["c"])), absf(float(q["a1"]) - float(s["c"]))) < 0.01
			if meets and absf(float(q["c"]) - float(s["a0"])) < 0.01:
				out.append([float(s["a0"]) - 0.1, float(s["a0"]) + 0.05, float(k["c0"]) + 0.005, float(k["c1"]) - 0.005])
			if meets and absf(float(q["c"]) - float(s["a1"])) < 0.01:
				out.append([float(s["a1"]) - 0.05, float(s["a1"]) + 0.1, float(k["c0"]) + 0.005, float(k["c1"]) - 0.005])
		if q["kind"] != "outer" or q["r"]["id"] != f["r"]["id"] or q["side"] != f["side"] or absf(float(q["c"]) - float(s["c"])) > 0.05 or not cuts(q, cfg):
			continue
		if absf(float(q["a0"]) - float(s["a1"])) < 0.01:
			out.append([float(s["a1"]) - 0.05, float(s["a1"]) + LAP, c0, c0 + LAP * 0.5])
		if absf(float(q["a1"]) - float(s["a0"])) < 0.01:
			out.append([float(s["a0"]) - LAP, float(s["a0"]) + 0.05, c0, c0 + LAP * 0.5])
	return out

# Where the building bends inwards its two walls end at the corner and leave a square gap in the brickwork, as thick as they are: a post
# inside the corner fills it, in every house (#938). It stands wholly behind both outer faces, or it would flicker through the shape. Every bend has one wall along
# x, so only those are asked. Returns [[a0, a1, c0, c1], ...].
static func plugs(s: Dictionary, rects: Array) -> Array:
	if s["axis"] != "x":
		return []
	var size: float = s["T"]  # the whole corner of the wall, up to the paint of the room
	var low: bool = s["side"] == "S"
	var c: float = s["c"]
	var outside := c - 0.1 if low else c + 0.1
	var out := []
	for end: Array in [[float(s["a0"]), -1.0], [float(s["a1"]), 1.0]]:
		if _inside(s, end[0] + 0.1 * end[1], outside, rects):
			var q: float = end[0] + size * end[1]
			out.append([minf(end[0], q), maxf(end[0], q), c if low else c - size, c + size if low else c])
	return out

static func _inside(s: Dictionary, a: float, c: float, rects: Array) -> bool:
	var x := c if s["axis"] == "z" else a
	var z := a if s["axis"] == "z" else c
	return rects.any(func(r): return r["id"] == s["r"]["id"] and x > r["x0"] and x < r["x1"] and z > r["z0"] and z < r["z1"])

static func build(items: Array, zone_of: Callable, cfg: Dictionary) -> void:
	for it in items:
		var id := String(it["id"])
		var k := of(id, cfg)
		if k.is_empty():
			continue
		var zone: Depot6Zone = zone_of.call(id)
		var shapes := pieces(k)
		var skin := not shapes.is_empty()
		for b in k.get("porch", []):
			if skin:
				zone.collider(b[0], b[1], b[2], b[3], b[4], b[5])
			else:
				zone.box(b[0], b[1], b[2], b[3], b[4], b[5], String(Depot6Walls.lookup(cfg["wallColor"], id)))
		for p: Dictionary in shapes:
			var r: Dictionary = it["rect"]
			var at: Array = p.get("at", [r["x0"], 0.0, r["z0"]])
			Depot6Shapes.place(zone, String(p["set"]), String(p["piece"]), {"o": Vector2(at[0], at[2]), "vv": OUT[p.get("out", "N")], "fy": float(at[1])})
			if p.has("hole"):
				var last: Dictionary = zone.shapes[-1]  # a wall is one layer
				last["layer"] = Depot6Walks.cut(last["layer"], Transform3D(Basis(Vector3.UP, last["yaw"]), last["pos"]), p["hole"])
