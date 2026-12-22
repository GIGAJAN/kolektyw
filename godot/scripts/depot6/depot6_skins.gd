# Depot 6 building skins (#804): a building whose outside is one baked shape (Depot6Shapes, tools/bake_depot_props.py) instead of
# flat boxes: windows set back in the wall, an uneven roof line, a porch. Numbers: shells.json "skins", by building id:
#   set, piece  the baked shape; its origin is the corner x0, z0 of the building's rectangle, x and z run like the map's.
#               set "" = no shape yet: the old walls stay and the porch is drawn as plain boxes.
#   depth       how much of the wall's thickness (from the outside) belongs to the shape. The rest stays the old box, so the
#               rooms look the same and no light gets through behind a window.
#   porch       boxes [x0, x1, y0, y1, z0, z1] in map metres, colliders. The shape itself is look only.
# The wall colliders never change. Doors, junk at the wall foot and lamps keep working from the same records.
class_name Depot6Skins
extends RefCounted

static func of(id: String, cfg: Dictionary) -> Dictionary:
	return (cfg.get("skins", {}) as Dictionary).get(id, {})

# Is the outside of this building drawn by a shape?
static func drawn(id: String, cfg: Dictionary) -> bool:
	return String(of(id, cfg).get("set", "")) != ""

# The part of an outer wall that stays a box: the inner strip, cut short at the building's outer corners (there its end would
# show in the face of the next wall). Returns {a0, a1, c0, c1}.
static func inner(s: Dictionary, rects: Array, cfg: Dictionary) -> Dictionary:
	var depth := float(of(String(s["r"]["id"]), cfg)["depth"])
	var low: bool = s["side"] == "W" or s["side"] == "S"
	var c: float = s["c"]
	var t: float = s["T"]
	var into := c + 0.1 if low else c - 0.1  # a line just inside the wall face
	var out := {"a0": s["a0"], "a1": s["a1"], "c0": c + depth if low else c - t, "c1": c + t if low else c - depth}
	if not _inside(s, float(s["a0"]) - 0.1, into, rects):
		out["a0"] += depth
	if not _inside(s, float(s["a1"]) + 0.1, into, rects):
		out["a1"] -= depth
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
		var skin := drawn(id, cfg)
		for b in k.get("porch", []):
			if skin:
				zone.collider(b[0], b[1], b[2], b[3], b[4], b[5])
			else:
				zone.box(b[0], b[1], b[2], b[3], b[4], b[5], String(Depot6Walls.lookup(cfg["wallColor"], id)))
		if skin:
			var r: Dictionary = it["rect"]
			Depot6Shapes.place(zone, String(k["set"]), String(k["piece"]), {"o": Vector2(r["x0"], r["z0"]), "vv": Vector2(0, 1), "fy": 0.0})
