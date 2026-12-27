# The wild allotments of depot 6 between the tin garages and the wagon graveyard (#1147, a look sample): what is left of the beds and the
# palings, a leaning tool shed and a heap of sleepers to hide behind, and the growth that thins out toward the garages. Where:
# data/depot6/wild_plots.json; how overgrown a spot is: Depot6GroundBlend.wild(), the same answer the ground is painted from.
# Only the shed and the heap are solid; everything else is low or thin and you wade through it, like the grass.
class_name Depot6WildPlots
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const SET := "wild"

static func build(zone: Depot6Zone) -> Dictionary:
	var d := GameData.load_data("depot6/wild_plots")
	for i in (d["beds"] as Array).size():
		var bed: Array = d["beds"][i]
		_place(zone, "bed%d" % i, Vector2(bed[0], bed[1]), float(bed[4]))
	for p: Array in d["pieces"]:
		_place(zone, String(p[0]), Vector2(p[1], p[2]), float(p[3]))
	for s: Array in d["solids"]:
		zone.collider(s[0], s[1], s[2], s[3], s[4], s[5])
	return {"solids": (d["solids"] as Array).size(), "pieces": (d["pieces"] as Array).size() + (d["beds"] as Array).size()}

static func _place(zone: Depot6Zone, piece: String, at: Vector2, degrees: float) -> void:
	var a := deg_to_rad(degrees)
	Depot6Shapes.place(zone, SET, piece, {"o": at, "vv": Vector2(sin(a), cos(a)), "fy": Depot6Relief.at(at.x, at.y)})

# Where nothing may grow, as a question: blocked.call(x, z, margin). Paths, the pieces, the beds near the garages, the heat node's yard.
static func blocked(areas: Dictionary) -> Callable:
	var d := GameData.load_data("depot6/wild_plots")
	var b: Dictionary = GameData.load_data("depot6/ground")["blend"]
	var infra := GameData.load_data("depot6/infra")  # the way through the graveyard and what stands beside it (#1154)
	var near := func(c: Array) -> bool: return c.any(func(s: Array) -> bool: return s[0].y > 77.0)
	var curves := Depot6GroundBlend.curves(areas, b) + Depot6Infra.curves().filter(near)
	var boxes := curves.map(func(c: Array) -> Rect2: return _bounds(c))
	var keep: Array = d["keep_clear"] + infra["keep_clear"]
	var path := float(d["growth"]["path"])
	return func(x: float, z: float, margin: float) -> bool:
		for k: Array in keep:
			if x > float(k[0]) - margin and x < float(k[1]) + margin and z > float(k[2]) - margin and z < float(k[3]) + margin:
				return true
		var q := Vector2(x, z)
		var by := maxf(path, margin)
		for i in curves.size():
			if (boxes[i] as Rect2).grow(by).has_point(q) and Depot6GroundBlend.off_paths([curves[i]], q) < by:
				return true
		return false

static func _bounds(c: Array) -> Rect2:
	var r := Rect2(c[0][0], Vector2.ZERO)
	for s: Array in c:
		r = r.expand((s[0] as Vector2) + Vector2.ONE * float(s[1])).expand((s[0] as Vector2) - Vector2.ONE * float(s[1]))
	return r

# Adds the strip's own growth to the cards of the graveyard (same meshes, no new draws): tried spots are kept with a chance that follows
# how wild the ground is there, so it straggles instead of ending. Returns [x, z, half width, kind] of everything grown.
static func grow(cards: Dictionary, areas: Dictionary, gy: Dictionary, g: Dictionary) -> Array:
	var w: Dictionary = GameData.load_data("depot6/wild_plots")["growth"]
	var b: Dictionary = GameData.load_data("depot6/ground")["blend"]
	var n := Depot6GroundBlend.noise(b)
	var no := blocked(areas)
	var solids := Depot6GraveyardGrowth._solids(gy, g)
	var r := RandomNumberGenerator.new()
	r.seed = int(w["seed"])
	var cell := float(g["cell"])
	var marks: Array[Vector2] = []  # points along the paths, a metre or so apart
	for c: Array in Depot6GroundBlend.curves(areas, b):
		for i in range(0, c.size(), 3):
			marks.append(c[i][0])
	var out := []
	var fixed := func() -> void:
		for f: Array in w["fixed"]:
			Depot6GraveyardGrowth._tuft(Depot6GraveyardGrowth._cards(cards, f[0], f[1], cell), f[0], f[1], f[2], r.randf() < float(w["dry"]), 4, r)
			out.append([f[0], f[1], 0.3, "tufts"])
	for f: Dictionary in w["fields"] + [{}] + w["fields_north"]:
		if f.is_empty():
			fixed.call()  # between the two lists, so what grew there before the northern fields came stays as it was
			continue
		var rc: Array = f["rect"]
		for kind: String in ["bushes", "weeds", "tufts"]:
			for i in int(f.get(kind, 0)):
				var q := Vector2(lerpf(rc[0], rc[1], r.randf()), lerpf(rc[2], rc[3], r.randf()))
				var chance := float(f["floor"]) + (1.0 - float(f["floor"])) * pow(Depot6GroundBlend.wild(b, n, q), float(w["fall"]))
				# they stand in clumps with bare ground between, not spread evenly
				chance *= smoothstep(-float(w["clump"]), float(w["clump"]), Depot6GroundBlend._wave(n, q, float(w["clump_m"]), 11.0))
				if kind == "tufts" and marks.any(func(m: Vector2) -> bool: return m.distance_to(q) < 0.8 + float(w["brim_m"])):
					chance += float(w["brim"])
				var size := Depot6GraveyardGrowth._bush_size(g["bushes"], r) * (0.6 + 0.4 * chance)
				var half := size.x * 0.5 if kind == "bushes" else 0.3
				if r.randf() > chance or no.call(q.x, q.y, half + 0.1) or Depot6GraveyardGrowth._blocked(solids, q.x, q.y, half + 0.1):
					continue
				var c := Depot6GraveyardGrowth._cards(cards, q.x, q.y, cell)
				match kind:
					"bushes":
						Depot6GraveyardGrowth._bush(c, q.x, q.y, size, g["bushes"], r)
					"weeds":
						Depot6GraveyardGrowth._weed(c, q.x, q.y, g["weeds"], r.randf() < float(w["dry"]), r)
					"tufts":
						Depot6GraveyardGrowth._tuft(c, q.x, q.y, lerpf(w["h"][0], w["h"][1], r.randf()) * (0.55 + 0.45 * chance), r.randf() < float(w["dry"]), 3 + r.randi() % 3, r)
				out.append([q.x, q.y, half, kind])
	return out
