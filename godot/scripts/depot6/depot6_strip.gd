# Depot 6 stage 6c part B2 (#507): the interiors of the canteen with baths (stolowka) and the material store (magMat), from
# godot/data/depot6/strip.json. Solid partitions (kitchen wall with a serving hatch, canteen/bath wall, the issue room wall with
# its issue window), lamperia / tile on the inside faces (flat quads, no colliders, the office's helpers), lino floors, counters
# on the sills and the furniture (depot6_strip_parts.gd). A prop that would stand in a keep-out (stairs and their approach,
# mezzanine landing and posts, every door gap +-1 m, the hatch and the window) is DROPPED and counted, never moved.
class_name Depot6Strip
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const SP := preload("res://scripts/depot6/depot6_strip_parts.gd")
const OPR := preload("res://scripts/depot6/depot6_office_props.gd")

# zone_of: Callable(building id) -> Depot6Zone; doors: the builder's door list (the automatic outer doors).
static func build(zone_of: Callable, doors: Array, partitions := []) -> Dictionary:
	var d: Dictionary = GameData.load_data("depot6/strip")
	var info := {"partitions": [], "colliders": [], "counters": [], "keep_hard": [], "keep_soft": [], "props_placed": 0, "props_dropped": [],
		"lamperia_quads": 0, "floor_quads": 0, "doors": []}
	Depot6OfficeSkin.walls(d)  # photo surfaces: the styles whose bands have a "look", the "flats"
	var wseed := float(hash(String(d["seed"])) % 1000) / 1000.0
	for w in d["walls"]:
		_wall(zone_of, d, w, wseed, info)
	for f in d["faces"]:
		var open := _outer_open(f, doors, float(d["doorTop"]))
		_face(zone_of, d, f, float(f.get("top", 4.5)), open, info)
	for fl in d["floors"]:
		Depot6Office._floor(zone_of.call(String(fl["place"])), d, fl, 0.0, info)
	info["floor_quads"] += Depot6OfficeSkin.flats(zone_of, d)
	for cn in d["counters"]:
		var b: Array = cn["box"]
		zone_of.call(String(cn["place"])).box(b[0], b[1], b[2], b[3], b[4], b[5], String(cn["colour"]), true)
		info["counters"].append(AABB(Vector3(b[0], b[2], b[4]), Vector3(b[1] - b[0], b[3] - b[2], b[5] - b[4])))
	_keep_outs(d, doors, info)
	for r in d["rooms"]:
		_room(zone_of.call("stolowka" if String(r["id"]) in ["dining", "kitchen", "bath"] else "magMat"), d, r, info)
	Depot6RoomSkin.dress(zone_of, info["partitions"])  # photo surfaces inside the buildings listed in wall_photo.json "insides" (#811)
	Depot6BrickRooms.dress(zone_of, info["partitions"] + partitions)  # and the brick rooms round the big halls, "brickRooms"; the halls took their own sides of the walls long ago
	return info

# --- partitions and lamperia ------------------------------------------------------------------------------------------

static func _wall(zone_of: Callable, d: Dictionary, w: Dictionary, wseed: float, info: Dictionary) -> void:
	var z: Depot6Zone = zone_of.call(String(w["place"]))
	var h := float(w["h"])
	var c0 := float(w["c"][0])
	var c1 := float(w["c"][1])
	var a0 := float(w["a"][0])
	var a1 := float(w["a"][1])
	var ops := []  # openings for the wall: doors and windows, sorted
	var cut := []  # lamperia cut-outs [a, b, top, bottom]
	var door_rects := []
	for g in w.get("doors", []):
		ops.append({"a": float(g[0]), "b": float(g[1]), "top": float(d["doorTop"])})
		cut.append([float(g[0]), float(g[1]), float(d["doorTop"]), 0.0])
		door_rects.append(Rect2(float(g[0]), c0, float(g[1]) - float(g[0]), c1 - c0))
	for g in w.get("windows", []):
		ops.append({"a": float(g[0]), "b": float(g[1]), "top": float(g[2]), "bottom": float(g[3])})
		cut.append([float(g[0]), float(g[1]), float(g[2]), float(g[3])])
	ops.sort_custom(func(p, q): return p["a"] < q["a"])
	z.wall_seed = wseed
	z.wall(String(w["axis"]), a0, a1, c0, c1, h, String(d["partColor"]), ops, true, 0.0)
	z.wall_seed = 0.5
	info["partitions"].append({"id": w["id"], "aabb": AABB(Vector3(a0, 0.0, c0), Vector3(a1 - a0, h, c1 - c0)), "doors": door_rects, "doorTop": float(d["doorTop"]), "windows": w.get("windows", [])})
	if String(w["lo"]) != "none":
		_face(zone_of, d, {"place": w["place"], "axis": w["axis"], "c": c0, "side": -1.0, "a": w["a"], "style": w["lo"]}, h, cut, info)
	if String(w["hi"]) != "none":
		_face(zone_of, d, {"place": w["place"], "axis": w["axis"], "c": c1, "side": 1.0, "a": w["a"], "style": w["hi"]}, h, cut, info)

# Cut-outs [a, b, top, bottom] of face f: the builder's outer doors and the see-through windows (Depot6Facade.records) that lie in
# its outer wall plane (0.4 behind it).
static func _outer_open(f: Dictionary, doors: Array, door_top: float) -> Array:
	var out := []
	var plane := float(f["c"]) - 0.4 * float(f["side"])
	for dr in doors:
		if dr["axis"] == f["axis"] and absf(float(dr["c"]) - plane) < 0.05 and float(dr["b"]) > float(f["a"][0]) and float(dr["a"]) < float(f["a"][1]):
			out.append([float(dr["a"]), float(dr["b"]), float(dr.get("top", door_top)), 0.0])
	for r: Dictionary in Depot6Facade.records:
		if r["id"] != f["place"] or r.has("skin") or r["axis"] != f["axis"] or absf(float(r["c"]) - plane) > 0.05:
			continue
		for w: Dictionary in Depot6Facade.holes_of(r["windows"]):
			if float(w["a1"]) > float(f["a"][0]) and float(w["a0"]) < float(f["a"][1]):
				out.append([float(w["a0"]), float(w["a1"]), float(w["y1"]), float(w["y0"])])
	return out

static func _face(zone_of: Callable, d: Dictionary, f: Dictionary, top: float, open: Array, info: Dictionary) -> void:
	Depot6Office._face(zone_of.call(String(f["place"])), d["styles"][String(f["style"])], {"axis": f["axis"], "c": float(f["c"]), "side": float(f["side"]),
		"a0": float(f["a"][0]), "a1": float(f["a"][1]), "y": 0.0, "top": top, "open": open}, info)

# --- keep-outs ---------------------------------------------------------------------------------------------------------

static func _rect(a: Array, grow := 0.0) -> Rect2:
	return Rect2(float(a[0]), float(a[2]), float(a[1]) - float(a[0]), float(a[3]) - float(a[2])).grow(grow)

# keep_hard / keep_soft: Array of [floor, Rect2]. hard = nothing at all (door gaps +0.1, stairs, hatch, window, posts, landing),
# soft = nothing solid (1 m round every door).
static func _keep_outs(d: Dictionary, doors: Array, info: Dictionary) -> void:
	for e in d["keep"]["hard"]:
		for fi in e.get("floors", [0]):
			info["keep_hard"].append([int(fi), _rect(e["rect"], float(e.get("grow", 0.0)))])
	var gap_rects: Array = []
	for p in info["partitions"]:
		gap_rects.append_array(p["doors"])
	for dr in doors:  # the automatic doors in the outer walls of the two buildings
		for pl in (d["places"] as Dictionary).values():
			var inside: bool = (dr["axis"] == "z" and float(dr["c"]) > float(pl[0]) - 0.01 and float(dr["c"]) < float(pl[1]) + 0.01 and float(dr["a"]) >= float(pl[2]) and float(dr["b"]) <= float(pl[3])) \
				or (dr["axis"] == "x" and float(dr["c"]) > float(pl[2]) - 0.01 and float(dr["c"]) < float(pl[3]) + 0.01 and float(dr["a"]) >= float(pl[0]) and float(dr["b"]) <= float(pl[1]))
			if inside:
				var r := Rect2(float(dr["c"]) - 0.2, float(dr["a"]), 0.8, float(dr["b"]) - float(dr["a"])) if dr["axis"] == "z" else Rect2(float(dr["a"]), float(dr["c"]) - 0.2, float(dr["b"]) - float(dr["a"]), 0.8)
				gap_rects.append(r)
				info["doors"].append(r)
	for r in gap_rects:
		info["keep_hard"].append([0, (r as Rect2).grow(0.1)])
		info["keep_soft"].append([0, (r as Rect2).grow(float(d["doorGrow"]))])

# --- furniture -----------------------------------------------------------------------------------------------------------

static func _room(z: Depot6Zone, d: Dictionary, r: Dictionary, info: Dictionary) -> void:
	var fi := int(r["floor"])
	var fy := float(r["y"])
	var ko := {"hard": [], "soft": [], "tall": []}
	for e in info["keep_hard"]:
		if int(e[0]) == fi:
			ko["hard"].append(e[1])
	for e in info["keep_soft"]:
		if int(e[0]) == fi:
			ko["soft"].append(e[1])
	var area := OPR._r(r["area"])
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s|%s" % [r["id"], d["seed"]])
	var taken: Array = []
	for p in r["props"]:
		var kind := String(p["k"])
		var k: Dictionary = d["kinds"][kind]
		var w := float(p.get("w", k["w"]))
		var dd := float(p.get("d", k["d"]))
		var pad_b := float(k.get("padB", 0.0))
		var pad_f := float(k.get("padF", 0.0))
		var flat: bool = k.get("flat", false)
		var solid: bool = k.get("solid", false)
		var at := Vector2(float(p["at"][0]), float(p["at"][1]))
		var vv: Vector2 = OPR.FACES[String(p["face"])][0]
		var uv: Vector2 = OPR.FACES[String(p["face"])][1]
		var c := {"z": z, "o": at - uv * w * 0.5 - vv * dd * 0.5, "uv": uv, "vv": vv, "fy": fy, "cols": []}
		var fp := OPR._bounds(c, 0.0, w, -pad_b, dd + pad_f)
		var why := OPR._why_not(fp, area, ko, taken, flat, solid, float(p.get("h", k["h"])))
		if why != "":
			info["props_dropped"].append("%s %s (%s)" % [r["id"], kind, why])
			continue
		SP.make(c, kind, p, k, rng)
		for a in c["cols"]:
			info["colliders"].append([fi, a])
		info["props_placed"] += 1
		if solid:
			taken.append(fp)
