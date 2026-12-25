# The planted poplars round depot 6 (#1098): rows of tall narrow Lombardy poplars by the works fence, nobody has looked after them
# since the eighties, so the spacing, sizes and leans have gone uneven. No lights, no shadows; the trunks are solid (colliders()). Real trunk and branches as far up as the player
# sees them close, the crown on crossed cards. plan() = which tree stands where, build() = the meshes. Numbers: data/depot6/poplars.json.
class_name Depot6Poplars
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const SHEET := "res://textures/photo/poplar_sheet.png"  # tools/bake_poplar_sheet.py: the rects below are its layout, in pixels
const SHEET_PX := Vector2(512, 1024)
const CROWN := Vector2(128, 512)
const CROWNS := 5  # the sixth is the dead one
const SHOOTS: Array[Rect2] = [Rect2(256, 512, 128, 256), Rect2(256, 768, 128, 256)]
const LITTER: Array[Rect2] = [Rect2(384, 512, 128, 128), Rect2(384, 640, 128, 128)]
const SUCKERS: Array[Rect2] = [Rect2(384, 768, 128, 128), Rect2(384, 896, 128, 128)]
const CROWN_FILL := 0.8  # the painted crown takes this share of its picture's width
const BARK := 1.0  # UV2.x, see shaders/poplar.gdshader
const WASHED := 2.0
const PEELED := 3.0
const SIDES := 9

# ---- which tree stands where
# One row as a list of trees: {pos: Vector2(x, z), kind: "tree" | "topped" | "stump" | "dead", h, crown (width), foot (across), lean:
# Vector2 (metres it leans per metre of height), seed}. The same numbers always give the same row.
static func plan(cfg: Dictionary, row: Dictionary) -> Array[Dictionary]:
	var r := RandomNumberGenerator.new()
	r.seed = int(row["seed"])
	var spots: Array[float] = []
	var s := float(row["from"])
	while s <= float(row["to"]) + 0.001:
		if not (row["gaps"] as Array).any(func(g: Array) -> bool: return s > float(g[0]) and s < float(g[1])):
			spots.append(s)
		s += r.randf_range(cfg["pitch"][0], cfg["pitch"][1])
	spots = spots.filter(func(_s: float) -> bool: return r.randf() >= float(cfg["bare"]))
	var kinds := _kinds(cfg, spots, row, r)
	var along := Vector2(1, 0) if row["axis"] == "x" else Vector2(0, 1)
	var across := Vector2(along.y, along.x)
	var j := float(cfg["jitter"])
	var out: Array[Dictionary] = []
	for i in spots.size():
		var a := spots[i]
		var t := {"kind": kinds[i], "h": r.randf_range(cfg["height"][0], cfg["height"][1]), "crown": r.randf_range(cfg["crown"][0], cfg["crown"][1]), "foot": r.randf_range(cfg["foot"][0], cfg["foot"][1]), "seed": r.randi()}
		if kinds[i] == "topped":
			t["h"] = r.randf_range(cfg["toppedHeight"][0], cfg["toppedHeight"][1])
		elif kinds[i] == "stump":
			t["h"] = r.randf_range(cfg["stumpHeight"][0], cfg["stumpHeight"][1])
		var tilt := tan(deg_to_rad(float(cfg["lean"]) * sqrt(r.randf())))
		var lean := Vector2.from_angle(r.randf() * TAU) * tilt  # x = along the row, y = across it
		for c in row["clear"]:  # a tree beside a road leans away from it: nothing hangs into the clearing
			if absf(a - (float(c[0]) + float(c[1])) * 0.5) < (float(c[1]) - float(c[0])) * 0.5 + 4.0:
				lean.x = absf(lean.x) * (-1.0 if a < float(c[0]) else 1.0)
				t["crown"] = minf(t["crown"], 2.0 * minf(absf(a - float(c[0])), absf(a - float(c[1]))))
		t["pos"] = along * a + across * (float(row["line"]) + r.randf_range(-j, j))
		t["lean"] = along * lean.x + across * lean.y
		out.append(t)
	return out

# So many are gone, sawn off or dead, never two of them side by side and never the pair at a gap: the row must still read as a row.
static func _kinds(cfg: Dictionary, spots: Array[float], row: Dictionary, r: RandomNumberGenerator) -> Array[String]:
	var n := spots.size()
	var out: Array[String] = []
	out.resize(n)
	out.fill("tree")
	var free: Array[int] = []
	for i in n:
		if not (row["gaps"] as Array).any(func(g: Array) -> bool: return minf(absf(spots[i] - float(g[0])), absf(spots[i] - float(g[1]))) < float(cfg["pitch"][0])):
			free.append(i)
	for k in [["dead", int(row["dead"])], ["stump", roundi(n * float(cfg["missing"]))], ["topped", roundi(n * float(cfg["topped"]))]]:
		for c in int(k[1]):
			if free.is_empty():
				return out
			var i: int = free[r.randi() % free.size()]
			out[i] = k[0]
			for near in [i - 1, i, i + 1]:
				free.erase(near)
	return out

# ---- solid trunks, as the groves have them: a box up to TRUNK_TOP, a stump only as high as it is
static func colliders(zone: Depot6Zone) -> void:
	var cfg := GameData.load_data("depot6/poplars")
	for row: Dictionary in cfg["rows"]:
		for t in plan(cfg, row):
			var half: float = float(t["foot"]) * 0.42  # the box is a little inside the flared foot
			var at: Vector2 = t["pos"]
			zone.collider(at.x - half, at.x + half, 0.0, minf(t["h"], Depot6Trees.TRUNK_TOP), at.y - half, at.y + half)

# ---- the meshes
# Adds the node "Poplars" to the map and returns it.
static func build(map: Node3D) -> Node3D:
	var cfg := GameData.load_data("depot6/poplars")
	var node := Node3D.new()
	node.name = "Poplars"
	map.add_child(node)
	var mat := _material(map, cfg)
	for row: Dictionary in cfg["rows"]:
		var parts := {}  # stretch of the row -> Batch
		var last := -1
		for t in plan(cfg, row):
			var s: float = t["pos"].x if row["axis"] == "x" else t["pos"].y
			var key := floori((s - float(row["from"])) / float(cfg["chunk"]))
			if not parts.has(key):
				parts[key] = Depot6Trees.Batch.new()
			last = _tree(parts[key], cfg, t, last)
		for key: int in parts:
			var m: Dictionary = (parts[key] as Depot6Trees.Batch).mesh()
			(m["mesh"] as ArrayMesh).surface_set_material(0, mat)
			var mi := MeshInstance3D.new()
			mi.name = "Row_%s_%d" % [row["id"], key]
			mi.mesh = m["mesh"]
			mi.position = m["pos"]
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.add_child(mi)
	return node

static func _material(map: Node3D, cfg: Dictionary) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/poplar.gdshader")
	mat.set_shader_parameter("sheet", load(SHEET))
	mat.set_shader_parameter("bark", load("res://textures/photo/growth_bark.png"))
	mat.set_shader_parameter("masks", load("res://textures/photo/wall_masks.png"))
	for k: String in cfg["shader"]:
		mat.set_shader_parameter(k, float(cfg["shader"][k]))
	var pal: Dictionary = (Palette.new().get_script() as GDScript).get_script_constant_map()
	for k: String in cfg["colors"]:
		mat.set_shader_parameter(k, pal[String(cfg["colors"][k])])
	var we := map.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if we != null:
		mat.set_shader_parameter("fog_color", we.environment.fog_light_color)
		mat.set_shader_parameter("fog_begin", we.environment.fog_depth_begin)
		mat.set_shader_parameter("fog_end", we.environment.fog_depth_end)
	return mat

# One tree. not_tile = the crown picture of its neighbour; returns its own.
static func _tree(b: Depot6Trees.Batch, cfg: Dictionary, t: Dictionary, not_tile: int) -> int:
	var r := RandomNumberGenerator.new()
	r.seed = t["seed"]
	var tone := r.randf()
	var foot := Vector3(t["pos"].x, 0.0, t["pos"].y)
	var lean := Vector3(t["lean"].x, 1.0, t["lean"].y)
	var h: float = t["h"]
	var kind: String = t["kind"]
	var half: float = t["foot"] * 0.5
	var leaves := r.randf_range(cfg["litter"][0], cfg["litter"][1]) * 0.5
	_flat(b, foot + Vector3(r.randf_range(-0.5, 0.5), 0.02 + r.randf() * 0.01, r.randf_range(-0.5, 0.5)), leaves, r.randf() * TAU, LITTER[r.randi() % 2], tone)
	if kind == "stump" or r.randf() < float(cfg["footShoots"]):
		var tall := r.randf_range(0.9, 1.9)
		var side := Vector3.RIGHT.rotated(Vector3.UP, r.randf() * TAU) * half * (0.4 if kind == "stump" else 0.9)
		_cross(b, foot + side - Vector3(0, 0.05, 0), lean, tall * 0.45, tall, [SUCKERS[r.randi() % 2]], 2, r, tone)
	if kind == "stump":
		_trunk(b, foot, lean, half, h, h, WASHED, r, tone)
		return not_tile
	if kind == "topped":
		_trunk(b, foot, lean, half, h, h * 1.7, WASHED, r, tone)
		var cut := foot + lean * (h - 0.25)
		var up := r.randf_range(cfg["shoots"][0], cfg["shoots"][1])
		_cross(b, cut, lean, up * 0.27, up, SHOOTS, 3, r, tone)
		_cross(b, foot + lean * h * 0.72, lean, up * 0.2, up * 0.6, SHOOTS, 2, r, tone)
		_limbs(b, cfg, foot, lean, half, h * 1.7, h * 0.75, 0.3, r, tone)
		return not_tile
	var dead := kind == "dead"
	_trunk(b, foot, lean, half, h * (0.72 if dead else 0.8), h, PEELED if dead else WASHED, r, tone)
	_limbs(b, cfg, foot, lean, half, h, float(cfg["limbs"]["to"]), 0.35 if dead else 1.0, r, tone)
	var width: float = t["crown"] / CROWN_FILL * 0.5
	if dead:
		_cross(b, foot, lean, width, h, [_crown(CROWNS)], 2, r, tone)
		return not_tile
	var tile := r.randi() % (CROWNS - 1)
	if tile >= not_tile and not_tile >= 0:
		tile += 1  # never the picture the neighbour has
	_cross(b, foot, lean, width, h, [_crown(tile), _crown((tile + 1 + r.randi() % (CROWNS - 1)) % CROWNS), _crown(tile)], 3, r, tone)
	return tile

static func _crown(i: int) -> Rect2:
	return Rect2(Vector2(i % 4, i / 4) * CROWN, CROWN)

# How thick the trunk is at height y: swollen at the foot, then a long even taper to nothing at `full`.
static func _thick(half: float, y: float, full: float) -> float:
	return half * (0.72 * pow(maxf(1.0 - y / full, 0.0), 0.8) + 0.28 * exp(-y * 2.4))

# The trunk up to `top` (it would end at `full`): furrowed at the foot, where the roots begin.
static func _trunk(b: Depot6Trees.Batch, foot: Vector3, lean: Vector3, half: float, top: float, full: float, kind: float, r: RandomNumberGenerator, tone: float) -> void:
	var ys: Array[float] = [-0.05]
	for y: float in [0.2, 0.55, 1.2, 2.4, 4.5, 7.5, 11.0, 15.0]:
		if y < top - 0.15:
			ys.append(y)
	ys.append(top)
	var turn := r.randf() * TAU
	var ribs := 3 + r.randi() % 2
	var cut := r.randf_range(0.1, 0.3) * half * 2.0 if top < full else 0.0  # sawn off at a slant
	var round_m := TAU * half
	var prev: Array[Vector3] = []
	for i in ys.size():
		var ring: Array[Vector3] = []
		for k in SIDES:
			var a := TAU * k / SIDES
			var rad := _thick(half, maxf(ys[i], 0.0), full) * (1.0 + 0.16 * exp(-maxf(ys[i], 0.0) * 0.9) * cos(a * ribs + turn))
			var y := ys[i] + (cut * cos(a + turn) if i == ys.size() - 1 else 0.0)
			ring.append(foot + lean * y + Vector3(cos(a), 0, sin(a)) * rad)
		if i > 0:
			for k in SIDES:
				var k2 := (k + 1) % SIDES
				var o := (prev[k] + prev[k2]) * 0.5 - foot - lean * ys[i - 1]
				o.y = 0.0
				var x0 := round_m * k / SIDES
				var x1 := round_m * (k + 1) / SIDES
				b.tri(prev[k], prev[k2], ring[k], Vector2(x0, ys[i - 1]), Vector2(x1, ys[i - 1]), Vector2(x0, ys[i]), o, Vector2(kind, tone))
				b.tri(prev[k2], ring[k2], ring[k], Vector2(x1, ys[i - 1]), Vector2(x1, ys[i]), Vector2(x0, ys[i]), o, Vector2(kind, tone))
		prev = ring
	if top < 4.0:  # only a stump shows its sawn face
		var mid := foot + lean * top
		for k in SIDES:
			var p := prev[k] - mid
			var q := prev[(k + 1) % SIDES] - mid
			b.tri(mid, prev[k], prev[(k + 1) % SIDES], Vector2(0, 3), Vector2(p.x, 3.0 + p.z), Vector2(q.x, 3.0 + q.z), Vector3.UP, Vector2(PEELED, tone))

# The branches the player sees close: out of the trunk at a slant, then up beside it.
static func _limbs(b: Depot6Trees.Batch, cfg: Dictionary, foot: Vector3, lean: Vector3, half: float, full: float, to: float, share: float, r: RandomNumberGenerator, tone: float) -> void:
	var first := b.uv2.size()
	var n: Dictionary = cfg["limbs"]
	var from := r.randf_range(n["from"][0], n["from"][1])
	var count := maxi(2, int(float(n["count"]) * share))
	var yaw := r.randf() * TAU
	for i in count:
		var y := lerpf(from, to, (i + (r.randf() if i > 0 else 0.0)) / count)
		yaw += 2.4 + r.randf_range(-0.5, 0.5)  # each a good turn round from the last
		var dir := Vector3.RIGHT.rotated(Vector3.UP, yaw)
		var rise := r.randf_range(n["rise"][0], n["rise"][1])
		var out := r.randf_range(n["out"][0], n["out"][1])
		var thick := minf(r.randf_range(n["r"][0], n["r"][1]), _thick(half, y, full) * 0.6)
		var pts: Array[Vector3] = []
		for q: Vector2 in [Vector2(0, 0), Vector2(0.55, 0.16), Vector2(0.85, 0.5), Vector2(1.0, 1.0)]:  # share of out, share of rise
			var side := dir.rotated(Vector3.UP, r.randf_range(-0.25, 0.25)) * (out * q.x + _thick(half, y, full) * 0.6)
			pts.append(foot + lean * (y + rise * q.y) + side)
		for k in 3:
			Depot6Trees._limb(b, pts[k], pts[k + 1], thick * (1.0 - k * 0.3), thick * (0.7 - k * 0.3) + 0.004, Depot6Trees.THIN, 4 if k == 0 else 3)
		for k in 2:  # a twig off it, upright again
			var p := pts[k + 1].lerp(pts[k + 2], r.randf())
			var tip := p + dir.rotated(Vector3.UP, r.randf_range(-1.4, 1.4)) * r.randf_range(0.1, 0.35) + lean * r.randf_range(0.9, 2.2)
			Depot6Trees._limb(b, p, tip, thick * 0.35, 0.005, Depot6Trees.THIN, 3)
	for i in range(first, b.uv2.size()):  # _limb writes the kinds of growth_photo.gdshader: make them ours
		b.uv2[i] = Vector2(BARK, tone)

# n upright cards crossed on one axis, each with the next of the pictures.
static func _cross(b: Depot6Trees.Batch, foot: Vector3, lean: Vector3, half: float, h: float, pics: Array, n: int, r: RandomNumberGenerator, tone: float) -> void:
	var yaw := r.randf() * PI
	for k in n:
		var along := Vector3.RIGHT.rotated(Vector3.UP, yaw + PI * k / n) * half
		_quad(b, [foot - along, foot + along, foot + along + lean * h, foot - along + lean * h], pics[k % pics.size()], r.randf() < 0.5, tone)

static func _flat(b: Depot6Trees.Batch, mid: Vector3, half: float, yaw: float, pic: Rect2, tone: float) -> void:
	var u := Vector3.RIGHT.rotated(Vector3.UP, yaw) * half
	var w := Vector3.BACK.rotated(Vector3.UP, yaw) * half
	_quad(b, [mid - u + w, mid + u + w, mid + u - w, mid - u - w], pic, false, tone)

# Corners: bottom left, bottom right, top right, top left of the picture.
static func _quad(b: Depot6Trees.Batch, p: Array, pic: Rect2, mirror: bool, tone: float) -> void:
	var a := pic.position / SHEET_PX
	var z := pic.end / SHEET_PX
	var t := [Vector2(a.x, z.y), z, Vector2(z.x, a.y), a]
	if mirror:
		t = [t[1], t[0], t[3], t[2]]
	for i: int in [0, 1, 2, 0, 2, 3]:
		b.v.append(p[i])
		b.n.append(Vector3.UP)
		b.uv.append(t[i])
		b.uv2.append(Vector2(0.0, tone))
