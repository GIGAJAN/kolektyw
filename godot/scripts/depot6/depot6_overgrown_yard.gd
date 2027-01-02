# The overgrown yard of depot 6 between the forge and the boiler works (#1275): the boiler of a steam locomotive nobody collected, waist-high
# grass that thins out toward a path of sunken slabs, a few thin trees, a table with an unfinished game of dominoes. Shapes:
# tools/depot_yard_overgrown_shapes.py, depot_yard_table_shapes.py; numbers: data/depot6/overgrown_yard.json. The boiler's colliders stay in
# depot6_works_yard.gd; here only the table, the benches and the new trunks are solid: you wade through the grass and step over the slabs.
class_name Depot6OvergrownYard
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const SET := "yardgrown"
const THINGS := "yardthings"

static func build(zone: Depot6Zone, works: Dictionary) -> Dictionary:
	var b: Dictionary = works["BOILER"]
	Depot6Shapes.place(zone, SET, "boiler", {"o": Vector2(b["x"], (float(b["z"][0]) + float(b["z"][1])) / 2.0), "vv": Vector2(0, 1), "fy": 0.0})
	var d: Dictionary = GameData.load_data("depot6/overgrown_yard")
	_slabs(zone, works["YARD_PATH"], int(d["slabs"]["looks"]))
	_table(zone, d["table"])
	var trees := _trees(zone, d["trees"])
	var grown := grow(d["grass"], works)
	var tris := 0
	for i in (grown["cells"] as Array).size():
		var m := (grown["cells"][i] as Depot6Trees.Batch).mesh()
		m["shadow"] = false  # thin blades: no shadow pass, like the graveyard's
		m["name"] = "yard_grass" if i == 0 else "yard_grass%d" % (i + 1)
		zone.custom_meshes.append(m)
		tris += int(m["tris"])
	return {"plants": grown["plants"], "grass_tris": tris, "tree_tris": trees}

# One of the baked slabs on every spot of the path, never the same one twice in a row; half of them lie the other way round.
static func _slabs(zone: Depot6Zone, path: Dictionary, looks: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = int(path["seed"]) + 1
	var was := -1
	for s: Dictionary in Depot6WorksYard.path(path):
		var k := r.randi() % looks
		if k == was:
			k = (k + 1) % looks
		was = k
		var yaw := float(s["yaw"]) + (PI if r.randf() < 0.5 else 0.0)
		Depot6Shapes.place(zone, THINGS, "slab%d" % k, {"o": s["at"], "vv": Vector2(sin(yaw), cos(yaw)), "fy": 0.0})

static func _table(zone: Depot6Zone, t: Dictionary) -> void:
	var q: Array = t["top"]
	Depot6Shapes.place(zone, THINGS, "table", {"o": Vector2((float(q[0]) + float(q[1])) / 2.0, (float(q[2]) + float(q[3])) / 2.0), "vv": Vector2(0, 1), "fy": 0.0})
	zone.collider(q[0], q[1], 0.0, t["y"], q[2], q[3])
	for b: Array in t["benches"]:
		zone.collider(b[0], b[1], 0.0, t["seat"], b[2], b[3])

# The trees of the JSON in one mesh with a shadow, each grown from its own seed; returns the triangles.
static func _trees(zone: Depot6Zone, list: Array) -> int:
	if list.is_empty():
		return 0
	var all := Depot6Trees.Batch.new()
	for t: Dictionary in list:
		_tree(all, t)
		var x := float(t["at"][0])
		var z := float(t["at"][1])
		var half := float(t["trunk"])
		zone.collider(x - half, x + half, 0.0, Depot6Trees.TRUNK_TOP, z - half, z + half)
	var m := all.mesh()
	m["name"] = "yard_trees"
	zone.custom_meshes.append(m)
	return int(m["tris"])

static func _tree(b: Depot6Trees.Batch, t: Dictionary) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = int(t["seed"])
	if String(t["kind"]) == "birch":
		Depot6Trees._birch(b, t["at"][0], t["at"][1], r, float(t["s"]))
	else:
		Depot6Trees._robinia(b, t["at"][0], t["at"][1], r, float(t["s"]))

# All the plants as cards, one batch per `cell` metres of the yard from south to north (what stands behind you is not drawn), the same every
# time: {cells, plants}.
static func grow(g: Dictionary, works: Dictionary) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = int(g["seed"])
	var n := FastNoiseLite.new()
	n.seed = int(g["seed"])
	n.frequency = 1.0 / float(g["clump_m"])
	var looks: Dictionary = GameData.load_data("depot6/shells")["graveyardGrowth"]
	var b: Dictionary = works["BOILER"]
	var rc: Array = g["rect"]
	var cells: Array = []
	for i in ceili((float(rc[3]) - float(rc[2])) / float(g["cell"])):
		cells.append(Depot6Trees.Batch.new())
	var slabs := Depot6WorksYard.path(works["YARD_PATH"])
	var plants := 0
	for kind: String in ["bushes", "weeds", "tufts", "low", "foot", "gaps"]:
		for i in int(g[kind]):
			var q := Vector2(r.randf_range(rc[0], rc[1]), r.randf_range(rc[2], rc[3]))
			if kind == "foot":  # close under the belly of the boiler, all round but the open end
				q = Vector2(float(b["x"]) + r.randf_range(0.7, 1.5) * (-1.0 if r.randf() < 0.65 else 1.0), r.randf_range(float(b["z"][0]) - 0.5, float(b["z"][1]) + 0.1))
			elif kind == "gaps":  # short stuff in the joints and along the rims of the slabs
				var by: Dictionary = slabs[r.randi() % slabs.size()]
				q = (by["at"] as Vector2) + Vector2(r.randf_range(-1.0, 1.0), r.randf_range(-1.0, 1.0))
			var thick := smoothstep(0.0, float(g["fade"]), _off_slabs(works, q) - float(g["path"]))
			thick *= smoothstep(0.0, float(g["edge"]), minf(q.y - float(rc[2]), float(rc[3]) + 0.6 - q.y))
			var chance := thick * clampf(1.0 + float(g["clump"]) * 2.0 * n.get_noise_2dv(q), 0.0, 1.0)
			if kind == "low":
				chance = 0.35 + 0.4 * thick  # short stuff goes on where the tall grass gives up
			elif kind in ["foot", "gaps"]:
				chance = 1.0
			if r.randf() > chance:
				continue
			var one := Depot6Trees.Batch.new()
			var dry := r.randf() < float(g["dry"])
			match kind:
				"bushes":
					var h := r.randf_range(g["bush"][0][0], g["bush"][0][1])
					Depot6GraveyardGrowth._bush(one, q.x, q.y, Vector2(h * r.randf_range(g["bush"][1][0], g["bush"][1][1]), h), looks["bushes"], r)
				"weeds":
					Depot6GraveyardGrowth._weed(one, q.x, q.y, looks["weeds"], dry, r)
				_:
					var span: Array = g["h"] if kind == "tufts" else g[kind + "_h"]
					Depot6GraveyardGrowth._tuft(one, q.x, q.y, r.randf_range(span[0], span[1]) * (0.6 + 0.4 * thick), dry, 3 + r.randi() % 3, r)
			if not fits(one, g, works, slabs if kind == "gaps" else []):
				continue
			var all: Depot6Trees.Batch = cells[clampi(floori((q.y - float(rc[2])) / float(g["cell"])), 0, cells.size() - 1)]
			all.v.append_array(one.v)
			all.n.append_array(one.n)
			all.uv.append_array(one.uv)
			all.uv2.append_array(one.uv2)
			plants += 1
	return {"cells": cells, "plants": plants}

# No part of any card in the boiler, in a wall, over the slabs or in the clear boxes. Cards are asked at 5 x 5 points, not only corners.
# slabs = given: it may grow right up to them (only short tufts do), not just beside the path.
static func fits(one: Depot6Trees.Batch, g: Dictionary, works: Dictionary, slabs: Array = []) -> bool:
	var b: Dictionary = works["BOILER"]
	for i in range(0, one.v.size(), 6):  # 0 = foot left, 1 = foot right, 2 = top right, 5 = top left
		for u in 5:
			for w in 5:
				var p := one.v[i].lerp(one.v[i + 1], u / 4.0).lerp(one.v[i + 5].lerp(one.v[i + 2], u / 4.0), w / 4.0)
				if p.x < float(g["walls"][0]) or p.x > float(g["walls"][1]):
					return false
				if slabs.is_empty() and _off_slabs(works, Vector2(p.x, p.z)) < float(g["path"]) or on_slab(slabs, works["YARD_PATH"]["size"], Vector2(p.x, p.z)):
					return false
				if p.z > float(b["z"][0]) - 0.03 and p.z < float(b["z"][1]) + 0.1 and Vector2(p.x - float(b["x"]), p.y - float(b["y"])).length() < float(b["r"]) + 0.01:
					return false
				for c: Array in g["clear"]:
					if p.x > float(c[0]) and p.x < float(c[1]) and p.z > float(c[2]) and p.z < float(c[3]):
						return false
	return true

static func on_slab(slabs: Array, size: Array, q: Vector2) -> bool:
	for s: Dictionary in slabs:
		var d := (q - (s["at"] as Vector2)).rotated(float(s["yaw"]))  # yaw turns x toward -z, a Vector2 angle the other way
		if absf(d.x) < float(size[0]) / 2.0 and absf(d.y) < float(size[1]) / 2.0:
			return true
	return false

# Would a bush of the old groves here hide the yard's slabs or the branch to the side door? Its cards reach about a metre.
static func shrub_covers_path(x: float, z: float) -> bool:
	if x < -23.6 or x > -14.0 or z < 73.5 or z > 100.5:
		return false
	return _off_slabs(Depot6Works.data(), Vector2(x, z)) < 1.6

# Metres from the middle line of the slab path and its branch.
static func _off_slabs(works: Dictionary, q: Vector2) -> float:
	var best := INF
	for line: Array in [works["YARD_PATH"]["pts"], works["YARD_PATH"]["branch"]]:
		for i in line.size() - 1:
			var on := Geometry2D.get_closest_point_to_segment(q, Vector2(line[i][0], line[i][1]), Vector2(line[i + 1][0], line[i + 1][1]))
			best = minf(best, on.distance_to(q))
	return best
