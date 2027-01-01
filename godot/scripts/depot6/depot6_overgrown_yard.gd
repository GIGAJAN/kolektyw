# The overgrown yard of depot 6 between the forge and the boiler works (#1275, a look sample): the boiler of a steam locomotive nobody
# collected, and waist-high grass round it that thins out toward the slabs. Shape: tools/depot_yard_overgrown_shapes.py; numbers:
# data/depot6/overgrown_yard.json. Look only: the boiler's colliders stay in depot6_works_yard.gd, and you wade through the grass.
class_name Depot6OvergrownYard
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const SET := "yardgrown"

static func build(zone: Depot6Zone, works: Dictionary) -> Dictionary:
	var b: Dictionary = works["BOILER"]
	Depot6Shapes.place(zone, SET, "boiler", {"o": Vector2(b["x"], (float(b["z"][0]) + float(b["z"][1])) / 2.0), "vv": Vector2(0, 1), "fy": 0.0})
	var g: Dictionary = GameData.load_data("depot6/overgrown_yard")["grass"]
	var grown := grow(g, works)
	var m := (grown["cards"] as Depot6Trees.Batch).mesh()
	m["shadow"] = false  # thin blades: no shadow pass, like the graveyard's
	m["name"] = "yard_grass"
	zone.custom_meshes.append(m)
	return {"plants": grown["plants"], "grass_tris": int(m["tris"])}

# All the plants in one batch of cards, the same every time: {cards, plants}.
static func grow(g: Dictionary, works: Dictionary) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = int(g["seed"])
	var n := FastNoiseLite.new()
	n.seed = int(g["seed"])
	n.frequency = 1.0 / float(g["clump_m"])
	var looks: Dictionary = GameData.load_data("depot6/shells")["graveyardGrowth"]
	var b: Dictionary = works["BOILER"]
	var rc: Array = g["rect"]
	var all := Depot6Trees.Batch.new()
	var plants := 0
	for kind: String in ["bushes", "weeds", "tufts", "low", "foot"]:
		for i in int(g[kind]):
			var q := Vector2(r.randf_range(rc[0], rc[1]), r.randf_range(rc[2], rc[3]))
			if kind == "foot":  # close under the belly of the boiler, all round but the open end
				q = Vector2(float(b["x"]) + r.randf_range(0.7, 1.5) * (-1.0 if r.randf() < 0.65 else 1.0), r.randf_range(float(b["z"][0]) - 0.5, float(b["z"][1]) + 0.1))
			var thick := smoothstep(0.0, float(g["fade"]), _off_slabs(works, q) - float(g["path"]))
			thick *= smoothstep(0.0, float(g["edge"]), minf(q.y - float(rc[2]), float(rc[3]) + 0.6 - q.y))
			var chance := thick * clampf(1.0 + float(g["clump"]) * 2.0 * n.get_noise_2dv(q), 0.0, 1.0)
			if kind == "low":
				chance = 0.35 + 0.4 * thick  # short stuff goes on where the tall grass gives up
			elif kind == "foot":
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
			if not fits(one, g, works):
				continue
			all.v.append_array(one.v)
			all.n.append_array(one.n)
			all.uv.append_array(one.uv)
			all.uv2.append_array(one.uv2)
			plants += 1
	return {"cards": all, "plants": plants}

# No part of any card in the boiler, in the wall, over the slabs or before the open end. Cards are asked at 5 x 5 points, not only corners.
static func fits(one: Depot6Trees.Batch, g: Dictionary, works: Dictionary) -> bool:
	var b: Dictionary = works["BOILER"]
	for i in range(0, one.v.size(), 6):  # 0 = foot left, 1 = foot right, 2 = top right, 5 = top left
		for u in 5:
			for w in 5:
				var p := one.v[i].lerp(one.v[i + 1], u / 4.0).lerp(one.v[i + 5].lerp(one.v[i + 2], u / 4.0), w / 4.0)
				if p.x > float(g["wall"]) or _off_slabs(works, Vector2(p.x, p.z)) < float(g["path"]):
					return false
				if p.z > float(b["z"][0]) - 0.03 and p.z < float(b["z"][1]) + 0.1 and Vector2(p.x - float(b["x"]), p.y - float(b["y"])).length() < float(b["r"]) + 0.01:
					return false
				for c: Array in g["clear"]:
					if p.x > float(c[0]) and p.x < float(c[1]) and p.z > float(c[2]) and p.z < float(c[3]):
						return false
	return true

# Metres from the middle line of the slab path and its branch.
static func _off_slabs(works: Dictionary, q: Vector2) -> float:
	var best := INF
	for line: Array in [works["YARD_PATH"]["pts"], works["YARD_PATH"]["branch"]]:
		for i in line.size() - 1:
			var on := Geometry2D.get_closest_point_to_segment(q, Vector2(line[i][0], line[i][1]), Vector2(line[i + 1][0], line[i + 1][1]))
			best = minf(best, on.distance_to(q))
	return best
