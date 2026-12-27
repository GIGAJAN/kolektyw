# Small dead infrastructure that ties the places of depot 6 together (#1147): a line of wooden poles from the station to the signal box, a
# sunken heat channel, a street pump, and the trodden paths between them. Where: data/depot6/infra.json; shapes: set "infra" of
# tools/bake_depot_props.py. Nothing here works, shines, hums or can be taken. The paths live here and not in areas.json, because the
# trees are planted from that list and would all jump.
class_name Depot6Infra
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const SET := "infra"
const NORTH := "infra_north"  # the pieces along the way through the wagon graveyard (#1154) have a picture of their own

static func build(zone: Depot6Zone) -> Dictionary:
	var d := GameData.load_data("depot6/infra")
	var stand := standing(d)
	for p: Array in stand:
		_place(zone, String(p[0]), Vector2(p[1], p[2]), float(p[3]), Depot6Relief.at(p[1], p[2]))
	for p: Array in hanging(d):
		_place(zone, String(p[0]), Vector2(p[1], p[3]), float(p[4]), float(p[2]))
	var north := standing(d["north"])
	for p: Array in north:
		_place(zone, String(p[0]), Vector2(p[1], p[2]), float(p[3]), Depot6Relief.at(p[1], p[2]), NORTH)
	for p: Array in _wires(d["north"], GameData.load_data("depot6/infra_north_wires")["mid"], "north_"):
		_place(zone, String(p[0]), Vector2(p[1], p[3]), float(p[4]), float(p[2]), NORTH)
	for s: Array in d["solids"]:
		var y := Depot6Relief.at((float(s[0]) + float(s[1])) * 0.5, (float(s[4]) + float(s[5])) * 0.5)
		zone.collider(s[0], s[1], y + float(s[2]), y + float(s[3]), s[4], s[5])
	var walls := hut_solids(d)
	for s: Array in walls:
		zone.collider(s[0], s[1], s[2], s[3], s[4], s[5])
	var grass := _feet(zone, d)
	return {"pieces": stand.size() + north.size(), "solids": (d["solids"] as Array).size() + walls.size(), "tufts": grass}

# The unfinished hut's foundation, walls and lintels as boxes [x0, x1, y0, y1, z0, z1], from the numbers its shape is made of.
static func hut_solids(d: Dictionary) -> Array:
	var h: Dictionary = d["hut"]
	var x := float(h["at"][0])
	var z := float(h["at"][1])
	var out := []
	for f: Array in h["foundation"]:
		out.append([x + f[0], x + f[1], 0.0, 0.25, z + f[2], z + f[3]])
	for w: Dictionary in h["walls"]:
		var lo := minf(w["out"], w["in"])
		var hi := maxf(w["out"], w["in"])
		for s: Array in w["steps"]:
			out.append([x + s[0], x + s[1], 0.0, s[2], z + lo, z + hi] if w["along"] == "x" else [x + lo, x + hi, 0.0, s[2], z + s[0], z + s[1]])
	for l: Array in h["lintels"]:
		out.append([x + l[0], x + l[1], l[2], l[3], z + l[4], z + l[5]])
	return out

# Everything that stands on the ground: [piece, x, z, degrees].
static func standing(d: Dictionary) -> Array:
	var out := (d["pieces"] as Array).duplicate()
	for p: Dictionary in d["poles"]:
		out.append([p["id"], p["x"], p["z"], 0.0])
		if p.has("fallen"):
			out.append(["%s_top" % p["id"], p["fallen"][0], p["fallen"][1], 0.0])
	return out

# Wires and what holds them on the houses: [piece, x, y, z, degrees]. A wire is modelled round the middle between its two ends.
static func hanging(d: Dictionary) -> Array:
	var out := []
	for h: Array in d["hooks"]:
		out.append(["hook_%s" % h[0], h[1], h[2], h[3], h[4]])
	return out + _wires(d, GameData.load_data("depot6/infra_wires")["mid"], "")

# mids = the middle of every whole wire, as the bake left them.
static func _wires(d: Dictionary, mids: Array, prefix: String) -> Array:
	var out := []
	for i in mids.size():
		out.append(["%swire%d" % [prefix, i], mids[i][0], 0.0, mids[i][1], 0.0])
	for i in (d["torn"] as Array).size():
		for p: Dictionary in d["poles"]:
			if p["id"] == d["torn"][i][0]:
				out.append(["%storn%d" % [prefix, i], p["x"], Depot6Relief.at(p["x"], p["z"]), p["z"], 0.0])
	return out

static func _place(zone: Depot6Zone, piece: String, at: Vector2, degrees: float, y: float, set_name := SET) -> void:
	var a := deg_to_rad(degrees)
	Depot6Shapes.place(zone, set_name, piece, {"o": at, "vv": Vector2(sin(a), cos(a)), "fy": y})

# The trodden paths as smooth curves, the same kind as the winding ones of areas.json.
static func curves() -> Array:
	var b: Dictionary = GameData.load_data("depot6/ground")["blend"]
	var n := Depot6GroundBlend.noise(b)
	return (GameData.load_data("depot6/infra")["paths"] as Array).map(func(p: Dictionary) -> Array: return Depot6GroundBlend.curve(p, b, n))

# Old grass round the foot of things, never on a path: it hides where they meet the ground.
static func _feet(zone: Depot6Zone, d: Dictionary) -> int:
	var r := RandomNumberGenerator.new()
	r.seed = int(d["growSeed"])
	var lines := curves()
	var cards := {}
	var count := 0
	for f: Array in d["feet"]:
		for i in int(f[3]):
			var a := r.randf() * TAU
			var q := Vector2(f[0], f[1]) + Vector2.from_angle(a) * float(f[2]) * (0.35 + 0.65 * sqrt(r.randf()))
			var h := float(f[4]) * lerpf(0.5, 1.0, r.randf())
			if Depot6GroundBlend.off_paths(lines, q) < 0.15:
				continue
			Depot6GraveyardGrowth._tuft(Depot6GraveyardGrowth._cards(cards, q.x, q.y, 40.0), q.x, q.y, h, r.randf() < 0.6, 3 + r.randi() % 3, r)
			count += 1
	for key: String in cards:
		var m := (cards[key] as Depot6Trees.Batch).mesh()
		if not m.is_empty():
			m["shadow"] = false
			zone.custom_meshes.append(m)
	return count

# On the finished ground map: the paths, and the wet black spots.
static func paint(p: Depot6GroundMap.Painter, g: Dictionary) -> void:
	var d := GameData.load_data("depot6/infra")
	var b: Dictionary = g["blend"]
	var n := Depot6GroundBlend.noise(b)
	for pa: Dictionary in d["paths"]:
		Depot6GroundBlend._path(p, Depot6GroundBlend.curve(pa, b, n), g, b, n, float(pa["weight"]))
	_spots(p, "dirt", d["bare"], n)
	_spots(p, "mud", d["mud"], n)

# Round-ish spots [x, z, radius] with a wandering edge.
static func _spots(p: Depot6GroundMap.Painter, kind: String, spots: Array, n: FastNoiseLite) -> void:
	var im: Image = p.imgs[kind]
	for m: Array in spots:
		var r := float(m[2]) + 0.6
		var box := p.px(m[0] - r, m[1] - r, m[0] + r, m[1] + r)
		for y in range(maxi(box.position.y, 0), mini(box.end.y, im.get_height())):
			for x in range(maxi(box.position.x, 0), mini(box.end.x, im.get_width())):
				var q := p.org + (Vector2(x, y) + Vector2(0.5, 0.5)) / p.res
				var w := clampf((float(m[2]) - q.distance_to(Vector2(m[0], m[1])) + 0.45 * Depot6GroundBlend._wave(n, q, 1.0, 12.0)) / 0.4, 0.0, 1.0)
				if w > im.get_pixel(x, y).r:
					im.set_pixel(x, y, Color(w, w, w))
