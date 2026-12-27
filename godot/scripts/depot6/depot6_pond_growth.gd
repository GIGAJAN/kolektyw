# What grows in and round the angler's pond of depot 6 (#1155): reeds and bulrushes standing in the shallows in uneven clumps, sedge and
# grass half drowned along the shore, a few bare bushes on the bank. See-through cards like the graveyard's, no collision: you wade
# through. Numbers: data/depot6/pond.json "growth"; picture: tools/depot_pond_reeds.py. All of it is two meshes.
class_name Depot6PondGrowth
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const SEDGE := 12  # first of its four cards; reeds are rows 0-1, bulrushes row 2

static var _mat: ShaderMaterial

static func material() -> ShaderMaterial:
	if _mat == null:
		_mat = Depot6Trees.material().duplicate()
		_mat.set_shader_parameter("cards", load("res://materials/depot6_props/pond_reeds.png"))
	return _mat

# Metres nothing may grow within, as a question: how far q is from the jetty, the things in the water, trodden spots and paths.
static func clearance(d: Dictionary) -> Callable:
	var boxes := [d["jetty"]["box"]] + (d["solids"] as Array)
	var lines := Depot6Infra.curves()
	return func(q: Vector2) -> float:
		var best := Depot6GroundBlend.off_paths(lines, q)
		for b: Array in boxes:
			best = minf(best, q.distance_to(q.clamp(Vector2(b[0], b[4]), Vector2(b[1], b[5]))))
		for t: Array in d["trodden"]:
			best = minf(best, q.distance_to(Vector2(t[0], t[1])) - float(t[2]))
		return best

# Returns everything grown as [x, z, height, kind] (reeds, sedge, bush).
static func build(zone: Depot6Zone, d: Dictionary) -> Array:
	var g: Dictionary = d["growth"]
	var r := RandomNumberGenerator.new()
	r.seed = int(g["seed"])
	var off := clearance(d)
	var free := float(g["free"])
	var cards := Depot6Trees.Batch.new()
	var out := []
	for c: Array in g["clumps"]:
		for i in int(c[5]):
			var a := r.randf() * TAU
			var l := Vector2.from_angle(a) * pow(r.randf(), 0.7)  # thick in the middle, a few stragglers
			var q := Vector2(c[0], c[1]) + Vector2(l.x * float(c[2]), l.y * float(c[3])).rotated(deg_to_rad(c[4]))
			var h := lerpf(c[6], c[7], r.randf()) * (1.0 - 0.35 * l.length())
			var deep := Depot6Relief.water(q.x, q.y)
			var yaw := r.randf() * PI
			var lean := Vector3(r.randf() - 0.35, 0.0, r.randf() - 0.5) * 0.22 * h  # the west wind has combed them
			var tile := int(c[8]) * 4 + int(r.randf() * 4.0)
			if deep <= 0.0 or deep > float(g["deepest"]) or off.call(q) < free:
				continue
			for k in 2 + int(r.randf() * 1.5):
				var b := yaw + k * PI * 0.4
				_card(cards, q, Vector3(cos(b), 0.0, sin(b)) * h * 0.30, Vector3(0.0, h * (1.0 - 0.12 * k), 0.0) + lean, tile / 4 * 4 + (tile + k) % 4, k == 1)
			out.append([q.x, q.y, h, "reeds"])
	var n := Depot6GroundBlend.noise(GameData.load_data("depot6/ground")["blend"])
	var rc: Rect2 = Depot6Relief.holes()[0]
	for band: String in ["sedge", "bank"]:
		var s: Dictionary = g[band]
		for i in int(s["tries"]):
			var q := rc.position + Vector2(r.randf(), r.randf()) * rc.size
			var y := Depot6Relief.at(q.x, q.y)
			var h := lerpf(s["h"][0], s["h"][1], r.randf())
			var yaw := r.randf() * PI
			var thick := smoothstep(-0.35, 0.45, Depot6GroundBlend._wave(n, q, float(s["clump_m"]), 16.0))
			var tile := SEDGE + int(r.randf() * 4.0)
			if r.randf() > thick or y < float(s["ground"][0]) or y >= float(s["ground"][1]) or off.call(q) < free:
				continue
			h *= 0.6 + 0.4 * thick
			for k in 2:
				var b := yaw + k * PI * 0.5
				_card(cards, q, Vector3(cos(b), 0.0, sin(b)) * h * 0.62, Vector3(0.0, h, 0.0), tile, k == 1)
			out.append([q.x, q.y, h, "sedge"])
	_add(zone, cards, material())
	var bare := Depot6Trees.Batch.new()
	var bu: Dictionary = zone.cfg["graveyardGrowth"]["bushes"]
	for b: Array in g["bushes"]:
		Depot6GraveyardGrowth._bush(bare, b[0], b[1], Vector2(b[2], b[3]), bu, r)
		out.append([b[0], b[1], b[3], "bush"])
	_add(zone, bare, Depot6Trees.material())
	return out

static func _card(c: Depot6Trees.Batch, q: Vector2, along: Vector3, up: Vector3, tile: int, mirror: bool) -> void:
	c.card(Vector3(q.x, Depot6Relief.at(q.x, q.y) - 0.05, q.y), along, up, tile, mirror)

static func _add(zone: Depot6Zone, b: Depot6Trees.Batch, mat: Material) -> void:
	var m := b.mesh()
	if m.is_empty():
		return
	(m["mesh"] as ArrayMesh).surface_set_material(0, mat)
	m["shadow"] = false  # thin blades: no shadow pass
	zone.custom_meshes.append(m)
