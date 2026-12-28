# Depot 6 stage 6c part B1 (#507): swing leaves and interiors of the garages, from data/depot6/garages.json.
# Garage rows g1_/g2_/g2b_: two 1.2 m leaves in each 2.4 m gap. About 60 % stay CLOSED (both leaves in the gap, solid), about
# 40 % are AJAR (one leaf shut, the other swung 90 deg out of the facade, solid) and only those get an interior: an old
# car or a few parts, plus a steel shelf at the back. The brick garages garMur (3 gates on the west wall, 2 inner walls)
# follow the same idea. The door gap and 1 m inside it
# stay free; a prop that would stand in a keep-out is DROPPED (never moved), like depot6_office_props.gd.
class_name Depot6Garages
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const GP := preload("res://scripts/depot6/depot6_garage_parts.gd")
const FACES := preload("res://scripts/depot6/depot6_office_props.gd").FACES
# Door line frame per facade: [a = along the wall, n = out of the building]
const DOOR := {"N": [Vector2(1, 0), Vector2(0, 1)], "S": [Vector2(1, 0), Vector2(0, -1)], "W": [Vector2(0, 1), Vector2(-1, 0)]}

# zone_of: Callable(building id) -> Depot6Zone. Returns what the test reads: garages, colliders, dropped.
static func build(zone_of: Callable) -> Dictionary:
	var d: Dictionary = GameData.load_data("depot6/garages")
	var bld: Dictionary = GameData.load_data("depot6/buildings")
	var sh: Dictionary = GameData.load_data("depot6/shells")
	var info := {"garages": [], "colliders": [], "leaf_colliders": [], "dropped": [], "keep": [], "props": 0, "cars": 0}
	var items := {}
	for it in bld["ITEMS"]:
		items[String(it["id"])] = it
	for row in d["rows"]:
		_row(zone_of, d, sh, items, row, info)
	_brick(zone_of, d, items, info)
	_garaz(zone_of, d, info)
	return info

static func _rng(id: String, d: Dictionary) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash("%s|%s" % [id, d["seed"]])
	return r

# A box given in the door frame: p = point on the outer face at the gap centre, a/n unit vectors, ranges along a and out of n.
static func _wbox(z: Depot6Zone, p: Vector2, a: Vector2, n: Vector2, a0: float, a1: float, n0: float, n1: float, y1: float, col: String, info: Dictionary) -> void:
	var q0 := p + a * a0 + n * n0
	var q1 := p + a * a1 + n * n1
	var x0 := minf(q0.x, q1.x)
	var x1 := maxf(q0.x, q1.x)
	var z0 := minf(q0.y, q1.y)
	var z1 := maxf(q0.y, q1.y)
	Depot6Sheds.aim(z, x0, z0, x1, z1, y1, Depot6Sheds.LEAF[col])  # photo sheet metal or boards (#714)
	z.box(x0, x1, 0.0, y1, z0, z1, Depot6Sheds.key("sheet"), true)
	(info["leaf_colliders"] as Array).append(AABB(Vector3(x0, 0.0, z0), Vector3(x1 - x0, y1, z1 - z0)))

# The two leaves of one gap. open_side 0 = both closed; +1 / -1 = the leaf hinged on that jamb is swung out.
static func _leaves(z: Depot6Zone, d: Dictionary, g: Dictionary, open_side: int, rng: RandomNumberGenerator, info: Dictionary) -> void:
	var lf: Dictionary = d["leaf"]
	var t := float(lf["t"])
	var hw: float = g["hw"]
	var col := String((lf["colours"] as Array)[rng.randi() % (lf["colours"] as Array).size()])
	var col2 := String((lf["colours"] as Array)[rng.randi() % (lf["colours"] as Array).size()])
	var m: float = -float(g["T"]) * 0.5  # the leaf plane: middle of the wall
	var p: Vector2 = g["p"]
	var a: Vector2 = g["a"]
	var n: Vector2 = g["n"]
	var h: float = g["top"]
	if open_side == 0:
		_wbox(z, p, a, n, -hw, 0.0, m - t * 0.5, m + t * 0.5, h, col, info)
		_wbox(z, p, a, n, 0.0, hw, m - t * 0.5, m + t * 0.5, h, col2, info)
		return
	var s := float(open_side)
	var lo := minf(0.0, -s * hw)  # the shut leaf covers the other half of the gap
	_wbox(z, p, a, n, lo, lo + hw, m - t * 0.5, m + t * 0.5, h, col, info)
	var jamb := s * hw  # the open leaf stands just outside the jamb, 90 deg to the facade
	_wbox(z, p, a, n, minf(jamb, jamb + s * t), maxf(jamb, jamb + s * t), 0.0, hw, h, col2, info)

# The baked car shapes (#801): taken in turn by the order of the cars, so all of them show.
const CARS := ["car_a", "car_b", "car_c"]

# Frame (Dictionary of Depot6GarageParts) of the inner rect of a garage whose door looks to `face`.
static func _frame(z: Depot6Zone, inner: Rect2, face: String) -> Dictionary:
	var uv: Vector2 = FACES[face][1]
	var vv: Vector2 = FACES[face][0]
	var o := inner.position
	match face:
		"S": o = inner.end
		"W": o = Vector2(inner.end.x, inner.position.y)
		"E": o = Vector2(inner.position.x, inner.end.y)
	return GP.with_axis({"z": z, "o": o, "uv": uv, "vv": vv, "fy": 0.0, "cols": []})

static func _interior(z: Depot6Zone, d: Dictionary, g: Dictionary, rng: RandomNumberGenerator, info: Dictionary) -> void:
	var inner: Rect2 = g["inner"]
	var face: String = g["face"]
	var c := _frame(z, inner, face)
	var w := inner.size.x if face in ["N", "S"] else inner.size.y
	var dep := inner.size.y if face in ["N", "S"] else inner.size.x
	var cd: Dictionary = d["car"]
	var free := dep - float(d["freeInside"])  # nothing beyond this depth: the door gap and 1 m inside stay free
	var sw := minf(w - 0.2, 2.3)
	var shelf_c := GP.sub(c, (w - sw) * 0.5, 0.0)
	Depot6OfficeParts._shelf(shelf_c, sw, 0.35, 2.0, rng)
	if g["kind"] == "car":
		var cw := float(cd["w"])
		var l := minf(float(cd["l"]), free - 0.45)
		var u0 := float(cd["aisle"]) if rng.randf() < 0.5 else w - float(cd["aisle"]) - cw  # the car hugs one side, an aisle on the other
		rng.randi()  # the old box car's paint and missing wheel: still drawn, so the rest of the garage stays as it was
		if rng.randf() < float(cd["missingWheelChance"]):
			rng.randi()
		var car := GP.sub(c, u0, 0.45)
		Depot6Shapes.place(z, "cars", CARS[info["cars"] % CARS.size()], car)
		info["cars"] += 1
		Depot6OfficeParts._col(car, 0.0, cw, 0.0, l, 1.4)  # the look is shaped, the collider stays one box
	else:
		GP.engine(GP.sub(c, 0.1, 0.45), 0.8, 0.7)
		GP.tyres(GP.sub(c, 0.1, 1.5), 0.6, 0.6, 3)
		GP.canister(GP.sub(c, 1.4, 1.5), 0.3, 0.2, "paintGreen")
		GP.bench(GP.sub(c, w - 1.3, 0.4), 1.2, 0.55)
	(info["colliders"] as Array).append_array(c["cols"])
	info["props"] += 1

# One gap: records it for the test and builds its leaves and (when ajar) the interior.
static func _garage(z: Depot6Zone, d: Dictionary, g: Dictionary, ajar: bool, rng: RandomNumberGenerator, info: Dictionary) -> void:
	var hw: float = g["hw"]
	var p: Vector2 = g["p"]
	var n: Vector2 = g["n"]
	var a: Vector2 = g["a"]
	var keep := _span(p + a * -(hw + 0.1), p + a * (hw + 0.1) + n * -(float(g["T"]) + float(d["freeInside"])))
	var side := (1 if rng.randf() < 0.5 else -1) if ajar else 0
	var mid: Vector2 = a * (float(side) * hw * 0.5)  # the open half of the gap: the shut leaf covers the other half
	var rec := {"id": g["id"], "gap": p, "ajar": ajar, "kind": "brick" if g.get("brick", false) else "row", "keep": keep, "from": p + mid + n * 1.6, "to": p + mid - n * (float(g["T"]) + 0.6)}
	(info["garages"] as Array).append(rec)
	_leaves(z, d, g, side, rng, info)
	if ajar:
		(info["keep"] as Array).append(keep)
		_interior(z, d, g, rng, info)

static func _span(p: Vector2, q: Vector2) -> Rect2:
	return Rect2(Vector2(minf(p.x, q.x), minf(p.y, q.y)), Vector2(absf(p.x - q.x), absf(p.y - q.y)))

static func _row(zone_of: Callable, d: Dictionary, sh: Dictionary, items: Dictionary, row: Dictionary, info: Dictionary) -> void:
	var gd: Dictionary = sh["garageDoor"]
	var pre := String(row["prefix"])
	var face := String((gd["side"] as Dictionary)[pre])
	var ids := []
	for id in items:
		if String(id).begins_with(pre):
			ids.append(id)
	ids.sort_custom(func(p, q): return int(String(p).substr(pre.length())) < int(String(q).substr(pre.length())))
	var pick := _rng(pre, d)
	var order := range(ids.size())
	for i in range(order.size() - 1, 0, -1):  # a seeded shuffle: the first `ajar` of it stand open
		var j := pick.randi() % (i + 1)
		var tmp = order[i]
		order[i] = order[j]
		order[j] = tmp
	var open: Array = order.slice(0, mini(int(row["ajar"]), order.size()))
	var T := float(gd["thick"])
	for i in ids.size():
		var r: Dictionary = items[ids[i]]["rect"]
		var rng := _rng(String(ids[i]), d)
		var ac := (float(r["x0"]) + float(r["x1"])) * 0.5
		var p := Vector2(ac, float(r["z1"]) if face == "N" else float(r["z0"]))
		var g := {"id": ids[i], "face": face, "kind": "car" if rng.randf() < 0.55 else "parts", "hw": float(gd["width"]) * 0.5, "top": float(gd["top"]), "T": T,
			"p": p, "a": DOOR[face][0], "n": DOOR[face][1],
			"inner": Rect2(float(r["x0"]) + T, float(r["z0"]) + T, float(r["x1"]) - float(r["x0"]) - 2.0 * T, float(r["z1"]) - float(r["z0"]) - 2.0 * T)}
		_garage(zone_of.call(ids[i]), d, g, open.has(i), rng, info)

static func _brick(zone_of: Callable, d: Dictionary, items: Dictionary, info: Dictionary) -> void:
	var b: Dictionary = d["brick"]
	var id := String(b["id"])
	var r: Dictionary = items[id]["rect"]
	var z: Depot6Zone = zone_of.call(id)
	var T := float(b["wallT"])
	var wz: Array = b["innerWallsZ"]
	var ix: Array = b["innerWallX"]
	var it := float(b["innerWallT"]) * 0.5
	for zz in wz:  # two thin solid walls split the building into three garages
		z.box(float(ix[0]), float(ix[1]), 0.0, float(b["height"]), float(zz) - it, float(zz) + it, String(b["colour"]), true)
	var cuts := [float(r["z0"]) + T] + (wz as Array).map(func(v): return float(v)) + [float(r["z1"]) - T]
	var gates: Array = b["gates"]
	for i in gates.size():
		var z0: float = cuts[i] + (it if i > 0 else 0.0)
		var z1: float = cuts[i + 1] - (it if i < gates.size() - 1 else 0.0)
		var rng := _rng("%s%d" % [id, i], d)
		var g := {"id": "%s_%d" % [id, i], "face": "W", "kind": "car", "brick": true, "hw": float(b["gateW"]) * 0.5, "top": float(b["gateTop"]), "T": T,
			"p": Vector2(float(r["x0"]), float(gates[i])), "a": DOOR["W"][0], "n": DOOR["W"][1],
			"inner": Rect2(float(r["x0"]) + T, z0, float(r["x1"]) - float(r["x0"]) - 2.0 * T, z1 - z0)}
		_garage(z, d, g, i == int(b["ajarIndex"]), rng, info)

# A garage building with its own props (block "garaz" of the data, none since #1163): each dropped when it would stand in a keep-out or
# on another solid prop.
static func _garaz(zone_of: Callable, d: Dictionary, info: Dictionary) -> void:
	if not d.has("garaz"):
		return
	var gz: Dictionary = d["garaz"]
	var z: Depot6Zone = zone_of.call(String(gz["id"]))
	var rng := _rng(String(gz["id"]), d)
	var keeps: Array = []
	for k in gz["keep"]:
		var kr := Rect2(float(k[0]), float(k[2]), float(k[1]) - float(k[0]), float(k[3]) - float(k[2]))
		keeps.append(kr)
		(info["keep"] as Array).append(kr)
	info["garaz_keep"] = keeps
	var taken: Array = []
	var paints: Array = d["car"]["colours"]
	for p in gz["props"]:
		var face := String(p["face"])
		var w := float(p["w"])
		var dd := float(p["d"])
		var uv: Vector2 = FACES[face][1]
		var vv: Vector2 = FACES[face][0]
		var centre := Vector2(float(p["at"][0]), float(p["at"][1]))
		var c := GP.with_axis({"z": z, "o": centre - uv * w * 0.5 - vv * dd * 0.5, "uv": uv, "vv": vv, "fy": 0.0, "cols": []})
		var r := Depot6OfficeParts._rect(c, 0.0, w, 0.0, dd + float(p.get("padF", 0.0)))
		var fp := Rect2(r[0], r[2], r[1] - r[0], r[3] - r[2])
		var k := String(p["k"])
		var solid := k != "canister"
		var why := ""
		for kr in keeps:
			if (kr as Rect2).intersects(fp):
				why = "keep-out"
		if why == "" and solid:
			for t in taken:
				if (t as Rect2).grow(-0.005).intersects(fp):
					why = "on another prop"
		if why != "":
			(info["dropped"] as Array).append("garaz %s (%s)" % [k, why])
			continue
		match k:
			"van": GP.van(c, w, dd, String(paints[rng.randi() % paints.size()]))
			"shelf": Depot6OfficeParts._shelf(c, w, dd, float(p["h"]), rng)
			"tyres": GP.tyres(c, w, dd, int(p["n"]))
			"canister": GP.canister(c, w, dd, "paintGreen")
			"bench": GP.bench(c, w, dd)
			"engine": GP.engine(c, w, dd)
			"desk": Depot6OfficeParts._desk(c, {"phone": false}, w, dd, float(p["h"]), rng)
			"cabinet": Depot6OfficeParts._cabinet(c, w, dd, float(p["h"]))
		if solid:
			taken.append(fp)
		(info["colliders"] as Array).append_array(c["cols"])
		info["props"] += 1
