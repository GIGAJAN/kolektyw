# Depot 6 stage 6c part A2 (#507): places the furniture of data/depot6/office.json ("props" of every room per floor, and of the
# gatehouses) with the kinds of depot6_office_parts.gd. A prop that would stand in a keep-out (stairs, doors, the corridor, the
# sight line out of a gatehouse window), outside its room or inside another prop is DROPPED and counted, never moved, so the
# data can never close a way. Positions are the same on every load (a seed per room); only small details vary between rooms.
class_name Depot6OfficeProps
extends RefCounted

const FACES := {"N": [Vector2(0, 1), Vector2(1, 0)], "E": [Vector2(1, 0), Vector2(0, -1)], "S": [Vector2(0, -1), Vector2(-1, 0)], "W": [Vector2(-1, 0), Vector2(0, 1)]}  # face -> [vv (out of the front), uv (along the width)]

static func _r(a: Array, grow := 0.0) -> Rect2:
	return Rect2(float(a[0]), float(a[2]), float(a[1]) - float(a[0]), float(a[3]) - float(a[2])).grow(grow)

# Keep-outs on floor fi: {hard: Array of Rect2 (nothing at all), soft: Rect2 (nothing solid), tall: Rect2 (nothing above 1.0 m)}.
static func keep_outs(d: Dictionary, fi: int, partitions: Array) -> Dictionary:
	var k: Dictionary = d["keep"]
	var out := {"hard": [], "soft": [], "tall": []}
	for e in k["hard"]:
		if Depot6Office.on_floor(e, fi):
			out["hard"].append(_r(e["rect"], float(e.get("grow", 0.0))))
	for e in k["soft"]:
		if Depot6Office.on_floor(e, fi):
			out["soft"].append(_r(e["rect"], float(e.get("grow", 0.0))))
	for e in k["tall"]:
		if Depot6Office.on_floor(e, fi):
			out["tall"].append(_r(e["rect"], float(e.get("grow", 0.0))))
	for p in partitions:  # every partition door: the gap itself (flat things too) and 1 m round it (anything solid)
		if int(p["floor"]) != fi:
			continue
		var bb: AABB = p["aabb"]
		for g in p["gaps"]:
			var r: Rect2 = Rect2(float(g[0]), bb.position.z, float(g[1]) - float(g[0]), bb.size.z) if p["axis"] == "x" else Rect2(bb.position.x, float(g[0]), bb.size.x, float(g[1]) - float(g[0]))
			out["hard"].append(r.grow(0.1))
			out["soft"].append(r.grow(float(d["keep"]["doorGrow"])))
	return out

# Places every prop. info gets props_placed (int), props_dropped (Array of "room fN kind why"), prop_colliders (AABBs) and prop_list.
static func place(zone_of: Callable, d: Dictionary, info: Dictionary) -> void:
	var placed := 0
	Depot6OfficeParts.phones.clear()
	var dropped: Array = []
	var cols: Array = []
	var list: Array = []
	var floors: Array = d["floors"]
	for fi in floors.size():
		var ko := keep_outs(d, fi, info["partitions"])
		for r in d["rooms"]:
			var props: Array = (r["props"] as Dictionary).get(str(fi), [])
			var area := _r(r.get("area", r["rect"]))
			_room(zone_of.call(String(d["zone"])), d, String(r["id"]), fi, float(floors[fi]["y"]), area, props, ko, placed, dropped, cols, list)
			placed = list.size()
	for g in d["gatehouses"]:
		var ko0 := keep_outs(d, 0, info["partitions"])
		_room(zone_of.call(String(g["zone"])), d, String(g["id"]), 0, 0.0, _r(g["rect"]), g["props"], ko0, placed, dropped, cols, list)
	info["props_placed"] = list.size()
	info["props_dropped"] = dropped
	info["prop_colliders"] = cols
	info["prop_list"] = list

static func _room(z: Depot6Zone, d: Dictionary, id: String, fi: int, fy: float, area: Rect2, props: Array, ko: Dictionary, _n: int, dropped: Array, cols: Array, list: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s|%d|%s" % [id, fi, d["seed"]])
	var taken: Array = []  # footprints of the solid props already in this room
	for p in props:
		if rng.randf() > float(p.get("chance", 1.0)):
			continue
		var kind := String(p["k"])
		var k: Dictionary = d["kinds"][kind]
		var w := float(p.get("w", k["w"]))
		var dd := float(p.get("d", k["d"]))
		var pad_b := float(p.get("padB", k.get("padB", 0.0)))
		var pad_f := float(p.get("padF", k.get("padF", 0.0)))
		var flat: bool = k.get("flat", false)
		var solid: bool = k.get("solid", false)
		var centre: Vector2
		var face: String
		if p.has("at"):
			centre = Vector2(float(p["at"][0]), float(p["at"][1]))
			face = String(p["face"])
		else:
			var wl := String(p["wall"])
			var length := area.size.x if wl in ["S", "N"] else area.size.y
			var u := float(p["u"])
			var a0 := u if u >= 0.0 else length + u - w
			var cross := pad_b + float(p.get("v", 0.0)) + dd * 0.5
			var along := a0 + w * 0.5
			match wl:
				"S": centre = Vector2(area.position.x + along, area.position.y + cross); face = "N"
				"N": centre = Vector2(area.position.x + along, area.end.y - cross); face = "S"
				"W": centre = Vector2(area.position.x + cross, area.position.y + along); face = "E"
				_: centre = Vector2(area.end.x - cross, area.position.y + along); face = "W"
		var vv: Vector2 = FACES[face][0]
		var uv: Vector2 = FACES[face][1]
		var c := {"z": z, "o": centre - uv * w * 0.5 - vv * dd * 0.5, "uv": uv, "vv": vv, "fy": fy, "cols": []}
		var fp := _bounds(c, 0.0, w, -pad_b, dd + pad_f)
		var why := _why_not(fp, area, ko, taken, flat, solid, float(k["h"]))
		if why != "":
			dropped.append("%s f%d %s (%s) at (%.1f, %.1f)" % [id, fi, kind, why, fp.position.x, fp.position.y])
			continue
		Depot6OfficeParts.make(c, kind, p, k, rng)
		cols.append_array(c["cols"])
		list.append({"room": id, "floor": fi, "kind": kind, "rect": fp})
		if solid:
			taken.append(fp)

static func _bounds(c: Dictionary, u0: float, u1: float, v0: float, v1: float) -> Rect2:
	var r := Depot6OfficeParts._rect(c, u0, u1, v0, v1)
	return Rect2(r[0], r[2], r[1] - r[0], r[3] - r[2])

static func _why_not(fp: Rect2, area: Rect2, ko: Dictionary, taken: Array, flat: bool, solid: bool, top: float) -> String:
	if not area.grow(0.001).encloses(fp):
		return "outside the room"
	for r in ko["hard"]:
		if (r as Rect2).intersects(fp):
			return "stairs or door gap"
	if flat or not solid:  # wall things and rugs may sit in the corridor and near doors, never in a door gap
		return ""
	for r in ko["soft"]:
		if (r as Rect2).intersects(fp):
			return "near a door or in the corridor"
	if top > 1.0:
		for r in ko["tall"]:
			if (r as Rect2).intersects(fp):
				return "in front of a window"
	for r in taken:
		if (r as Rect2).grow(-0.005).intersects(fp):
			return "on another prop"
	return ""
