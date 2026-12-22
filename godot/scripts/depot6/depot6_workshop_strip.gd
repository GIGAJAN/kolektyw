# Depot 6 workshop service strip (#606): three floors of rooms along the north wall of the workshops (warsztaty), numbers in
# godot/data/depot6/halls/warsztaty/buildings.json "STRIP". The slabs, the stairs and the balcony are levels.json (depot6_levels.gd);
# this script draws what stands on them: the hall-side wall (doors and the issue window on the ground floor, balcony doors on the
# first floor), the partitions between the rooms with their door gaps, the handrails round the stair holes, and the furniture of
# every room. Model: the back rooms (depot6_cells.gd _partitions) and the canteen (depot6_strip.gd). Everything goes into the
# zone of the hall cell, so it is drawn only while the hall is. A prop that would stand in a keep-out (a door gap and 1 m round
# it, a stair flight and its feet, the future roof door) or on another prop is DROPPED and counted, never moved.
class_name Depot6WorkshopStrip
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const WP := preload("res://scripts/depot6/depot6_wstrip_parts.gd")

# zone: the interior zone of the hall cell that holds the workshops; bld: depot6/buildings; lv: depot6/levels; doors: the builder's door list.
static func build(zone: Depot6Zone, bld: Dictionary, lv: Dictionary, cfg: Dictionary, doors: Array) -> Dictionary:
	var d: Dictionary = bld["STRIP"]
	var info := {"partitions": [], "rooms": [], "gaps": [], "props": [], "dropped": [], "colliders": [], "solid": [], "rails": 0}
	var floors: Array = d["floors"]
	var slab_t := float(cfg["levels"]["slabT"])
	var wseed := float(hash(String(d["seed"])) % 1000) / 1000.0
	for fi in floors.size():
		_walls(zone, d, floors[fi], fi, slab_t, wseed, cfg, info)
	Depot6HallSkin.back_wall(zone, String(d["host"]))  # the hall side of these walls wears the hall's photo plaster (#648)
	Depot6HallSkin.strip_rooms(zone)  # and the rooms their own
	var pen := Depot6HallSkin.furniture_pen(zone)
	var rl: Dictionary = cfg["levels"]["rail"]
	for r in d["rails"]:  # pipe railings on the open edge of a stair hole (#896); the collider is a flat box, solid like every handrail
		var a: Array = r["rect"]
		zone.collider(a[0], a[1], r["y"], float(r["y"]) + float(rl["h"]), a[2], a[3])
		Depot6Rails.along(pen, [zone.boxes[-1]], float(r["y"]), rl)
		info["rails"] += 1
	_furnish(zone, d, lv, cfg, doors, info, pen)
	Depot6HallSkin.furniture_done(zone, pen)
	return info

static func room_area(d: Dictionary, room: Dictionary, cfg: Dictionary) -> Rect2:
	var wt := float(cfg["wallT"])  # outer wall of the hall at the two ends, thin partitions between the rooms
	var t := float(cfg["innerT"])
	var a := float(room["x"][0])
	var b := float(room["x"][1])
	var x0 := a + (wt if is_equal_approx(a, float(d["x0"])) else t / 2.0)
	var x1 := b - (wt if is_equal_approx(b, float(d["x1"])) else t / 2.0)
	var z0 := float(d["z0"]) + t
	var z1 := float(d["z1"]) - wt / 2.0  # the shared wall with the annex stands on z1 (0.4 thick, centred)
	return Rect2(x0, z0, x1 - x0, z1 - z0)

# The hall-side wall of one floor and the partitions between its rooms.
static func _walls(zone: Depot6Zone, d: Dictionary, f: Dictionary, fi: int, slab_t: float, wseed: float, cfg: Dictionary, info: Dictionary) -> void:
	var t := float(cfg["innerT"])
	var wt := float(cfg["wallT"])
	var base := float(f["h0"])
	var h := float(f["h1"]) - (slab_t if f.get("ceiling", true) else 0.0) - base  # a floor's walls stop under the slab above
	var top := float(d["doorTop"])
	var z0 := float(d["z0"])
	var ops := []
	for g in f.get("hall", []):
		ops.append({"a": float(g[0]), "b": float(g[1]), "top": top})
		info["gaps"].append({"floor": fi, "rect": Rect2(float(g[0]), z0, float(g[1]) - float(g[0]), t)})
	for g in f.get("windows", []):  # the issue window: sill and top above the floor
		ops.append({"a": float(g[0]), "b": float(g[1]), "top": float(g[2]), "bottom": float(g[3])})
	ops.sort_custom(func(p, q): return p["a"] < q["a"])
	zone.wall_seed = wseed
	zone.wall("x", float(d["x0"]) + wt, float(d["x1"]) - wt, z0, z0 + t, h, String(d["color"]), ops, true, base)
	var z1 := float(d["z1"]) - wt / 2.0
	var rooms: Array = f["rooms"]
	for i in range(1, rooms.size()):
		var x := float(rooms[i]["x"][0])
		var pops := []
		for g in f.get("part", []):
			if is_equal_approx(float(g[0]), x):
				pops.append({"a": float(g[1]), "b": float(g[2]), "top": top})
				info["gaps"].append({"floor": fi, "rect": Rect2(x - t / 2.0, float(g[1]), t, float(g[2]) - float(g[1]))})
		pops.sort_custom(func(p, q): return p["a"] < q["a"])
		zone.wall("z", z0 + t, z1, x - t / 2.0, x + t / 2.0, h, String(d["color"]), pops, true, base)
		info["partitions"].append({"floor": fi, "x": x, "doors": pops.size()})
	zone.wall_seed = 0.5

# --- furniture ------------------------------------------------------------------------------------------------------

static func _rect(a: Array, grow := 0.0) -> Rect2:
	return Rect2(float(a[0]), float(a[2]), float(a[1]) - float(a[0]), float(a[3]) - float(a[2])).grow(grow)

# Floor index whose floor stands at height y.
static func _floor_at(floors: Array, y: float) -> int:
	for i in floors.size():
		if absf(float(floors[i]["h0"]) - y) < 0.05:
			return i
	return -1

static func _keep_outs(d: Dictionary, lv: Dictionary, doors: Array, info: Dictionary, grow: float) -> Array:
	var floors: Array = d["floors"]
	var out := []
	for i in floors.size():
		out.append({"hard": [], "soft": [], "tall": []})
	for g in info["gaps"]:
		var r: Rect2 = g["rect"]
		out[g["floor"]]["hard"].append(r.grow(0.1))
		out[g["floor"]]["soft"].append(r.grow(grow))
	var strip := Rect2(float(d["x0"]), float(d["z0"]), float(d["x1"]) - float(d["x0"]), float(d["z1"]) - float(d["z0"]))
	for dr in doors:  # the automatic doors in the outer walls of the strip (ground floor)
		var r := Rect2(float(dr["c"]) - 0.2, float(dr["a"]), 0.8, float(dr["b"]) - float(dr["a"])) if dr["axis"] == "z" else Rect2(float(dr["a"]), float(dr["c"]) - 0.2, float(dr["b"]) - float(dr["a"]), 0.8)
		if r.intersects(strip):
			out[0]["hard"].append(r.grow(0.1))
			out[0]["soft"].append(r.grow(grow))
	for s in lv["STAIRS_UP"]:  # a flight and its feet, on the floor it starts on and the floor it arrives on
		if s.get("host", "") != d["host"]:
			continue
		var r := Depot6Levels.rect(s["rect"])
		for y in [float(s.get("from", 0.0)), float(s["to"])]:
			var fi := _floor_at(floors, y)
			if fi >= 0:
				out[fi]["hard"].append(r.grow(0.3))
				out[fi]["soft"].append(r.grow(grow))
	for e in d.get("keep", []):
		for fi in e.get("floors", range(floors.size())):
			out[int(fi)]["hard"].append(_rect(e["rect"]))
	return out

static func _furnish(zone: Depot6Zone, d: Dictionary, lv: Dictionary, cfg: Dictionary, doors: Array, info: Dictionary, pen: Depot6HallSkin.Furniture) -> void:
	var kinds: Dictionary = (GameData.load_data("depot6/office")["kinds"] as Dictionary).duplicate()
	kinds.merge(GameData.load_data("depot6/strip")["kinds"], true)
	kinds.merge(d.get("kinds", {}), true)
	var idata: Dictionary = GameData.load_data("depot6/interiors")
	var floors: Array = d["floors"]
	var kos := _keep_outs(d, lv, doors, info, float(d["doorGrow"]))
	for fi in floors.size():
		var f: Dictionary = floors[fi]
		var fy := float(cfg["floorH"]) if fi == 0 else float(f["h0"])
		for room in f["rooms"]:
			var area := room_area(d, room, cfg)
			info["rooms"].append({"id": String(room["id"]), "name": String(room.get("name", "")), "floor": fi, "rect": area, "y": fy})
			var rng := RandomNumberGenerator.new()
			rng.seed = hash("%s|%d|%s" % [room["id"], fi, d["seed"]])
			var taken: Array = []
			zone.merge = pen  # wall props: steel, sheet, wood and paper from photos (#648)
			for p in room.get("props", []):
				_wall_prop(zone, p, kinds, area, fy, fi, String(room["id"]), kos[fi], taken, rng, info)
			zone.merge = pen.under
			zone.merge.remap = idata.get("ps1", {})  # PS1 textures on prop surfaces only, as in the hall interiors (#472)
			for p in room.get("floor", []):
				_floor_prop(zone, p, idata, area, fy, fi, String(room["id"]), kos[fi], taken, info)
			zone.merge.remap = {}

# A prop against a wall of the room: wall S/N/W/E, u along the wall (negative = from its end), v = gap to the wall.
static func _wall_prop(zone: Depot6Zone, p: Dictionary, kinds: Dictionary, area: Rect2, fy: float, fi: int, id: String, ko: Dictionary, taken: Array, rng: RandomNumberGenerator, info: Dictionary) -> void:
	if rng.randf() > float(p.get("chance", 1.0)):
		return
	var kind := String(p["k"])
	var k: Dictionary = kinds[kind]
	var w := float(p.get("w", k["w"]))
	var dd := float(p.get("d", k["d"]))
	var pad_b := float(p.get("padB", k.get("padB", 0.0)))
	var pad_f := float(p.get("padF", k.get("padF", 0.0)))
	var wl := String(p["wall"])
	var length := area.size.x if wl in ["S", "N"] else area.size.y
	var u := float(p["u"])
	var a0 := u if u >= 0.0 else length + u - w
	var cross := pad_b + float(p.get("v", 0.0)) + dd * 0.5
	var along := a0 + w * 0.5
	var centre: Vector2
	var face: String
	match wl:
		"S": centre = Vector2(area.position.x + along, area.position.y + cross); face = "N"
		"N": centre = Vector2(area.position.x + along, area.end.y - cross); face = "S"
		"W": centre = Vector2(area.position.x + cross, area.position.y + along); face = "E"
		_: centre = Vector2(area.end.x - cross, area.position.y + along); face = "W"
	var vv: Vector2 = Depot6OfficeProps.FACES[face][0]
	var uv: Vector2 = Depot6OfficeProps.FACES[face][1]
	var c := {"z": zone, "o": centre - uv * w * 0.5 - vv * dd * 0.5, "uv": uv, "vv": vv, "fy": fy, "cols": []}
	var fp := Depot6OfficeProps._bounds(c, 0.0, w, -pad_b, dd + pad_f)
	var flat: bool = k.get("flat", false)
	var solid: bool = k.get("solid", false)
	var why := Depot6OfficeProps._why_not(fp, area, ko, taken, flat, solid, float(p.get("h", k["h"])))
	if why != "":
		info["dropped"].append("%s f%d %s (%s)" % [id, fi, kind, why])
		return
	WP.make(c, kind, p, k, rng)
	for a in c["cols"]:
		info["colliders"].append({"floor": fi, "box": a})
	info["props"].append({"room": id, "floor": fi, "kind": kind, "rect": fp})
	if solid:
		taken.append(fp)
		info["solid"].append({"floor": fi, "rect": fp})

# A hall prop (bench, pallet, drum, trolley ...: depot6_hall_parts.gd) at x, z standing on this floor.
static func _floor_prop(zone: Depot6Zone, p: Dictionary, idata: Dictionary, area: Rect2, fy: float, fi: int, id: String, ko: Dictionary, taken: Array, info: Dictionary) -> void:
	var defs: Dictionary = idata["defs"]
	var fp: Array = Depot6HallParts.footprint(p, defs, fy)
	var r: Rect2 = fp[0]
	if r.size != Vector2.ZERO:
		var why := Depot6OfficeProps._why_not(r, area, ko, taken, false, true, 0.0)
		if why != "":
			info["dropped"].append("%s f%d %s (%s)" % [id, fi, p["k"], why])
			return
		taken.append(r)
		info["solid"].append({"floor": fi, "rect": r})
	zone.merge.prop_pt = Vector2(float(p["x"]), float(p["z"]))
	Depot6HallParts.make(zone, p, defs, fy)
	zone.merge.prop_pt = Vector2(INF, INF)
	info["props"].append({"room": id, "floor": fi, "kind": String(p["k"]), "rect": r})
