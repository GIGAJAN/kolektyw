# What lies beyond the fence of depot 6 (#746), so the map does not end like an island: a dense wood close to the fence that nobody can
# see through, the ground up to its foot, gaps in it for the tracks and the road, and a chimney, pylons and a far tree line over the
# tree tops. SAMPLE: the east side only. Visual only: no colliders, no lights, no shadows; the player is stopped by the walls of the map
# as before. Everything is flat cards merged into a few meshes with one material. Numbers: data/depot6/surroundings.json.
class_name Depot6Surroundings
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const SHEET := "res://textures/photo/forest_sheet.png"  # tools/bake_forest_sheet.py: the rects below are its layout, in pixels
const TREE := Vector2(96, 192)
const THICKET := Rect2(0, 384, 256, 128)
const FAR := Rect2(256, 384, 192, 64)
const RED_LAMP := Rect2(260, 452, 8, 8)
const WARM_LAMP := Rect2(276, 452, 8, 8)
const PYLON := Rect2(448, 384, 64, 128)
const CONCRETE := Rect2(480, 0, 16, 384)
const STEEL := Rect2(500, 100, 8, 100)
const PYLON_ARMS := [[0.68, 0.34], [0.8, 0.46]]  # share of the height, share of the width: where the wires hang in the picture

# Cards on their way to one mesh per chunk of the map.
class Cards:
	var chunk := 80.0
	var parts := {}  # chunk -> [vertices, uv, colours]

	func quad(a: Vector3, b: Vector3, up: Vector3, px: Rect2, c: Color, mirror := false, whole := false) -> void:
		var mid := (a + b) * 0.5
		var key := Vector2i(9999, 0) if whole else Vector2i(floori(mid.x / chunk), floori(mid.z / chunk))
		if not parts.has(key):
			parts[key] = [PackedVector3Array(), PackedVector2Array(), PackedColorArray()]
		var u0 := px.position.x / 512.0
		var u1 := px.end.x / 512.0
		if mirror:
			var t := u0
			u0 = u1
			u1 = t
		var v0 := px.position.y / 512.0
		var v1 := px.end.y / 512.0
		var v: PackedVector3Array = parts[key][0]  # typed variables, not casts: a cast would append to a copy
		var uv: PackedVector2Array = parts[key][1]
		var col: PackedColorArray = parts[key][2]
		v.append_array([a, b, b + up, a, b + up, a + up])
		uv.append_array([Vector2(u0, v1), Vector2(u1, v1), Vector2(u1, v0), Vector2(u0, v1), Vector2(u1, v0), Vector2(u0, v0)])
		for i in 6:
			col.append(c)

# Adds the node "Surroundings" to the map and returns it.
static func build(map: Node3D) -> Node3D:
	var cfg := GameData.load_data("depot6/surroundings")
	var node := Node3D.new()
	node.name = "Surroundings"
	map.add_child(node)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(cfg["seed"])
	_ground(node, cfg)
	_tracks(node, cfg)
	var cards := Cards.new()
	cards.chunk = float(cfg["forest"]["chunk"])
	_forest(cards, cfg, rng)
	_above(cards, cfg["above"])
	var mat := _material(map, cfg)
	for key: Vector2i in cards.parts:
		_mesh(node, "Wood_%d_%d" % [key.x, key.y], Mesh.PRIMITIVE_TRIANGLES, cards.parts[key], mat)
	_mesh(node, "Wires", Mesh.PRIMITIVE_LINES, _wires(cfg["above"]["pylons"]), mat)
	return node

static func _material(map: Node3D, cfg: Dictionary) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/forest_wall.gdshader")
	mat.set_shader_parameter("sheet", load(SHEET))
	for k: String in cfg["shader"]:
		mat.set_shader_parameter(k, float(cfg["shader"][k]))
	var pal: Dictionary = (Palette.new().get_script() as GDScript).get_script_constant_map()
	for k: String in cfg["colors"]:
		mat.set_shader_parameter(k, pal[String(cfg["colors"][k])])
	var we := map.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if we != null:  # the wood stands in the same fog and under the same sky as the rest of the map
		mat.set_shader_parameter("fog_color", we.environment.fog_light_color)
		mat.set_shader_parameter("fog_begin", we.environment.fog_depth_begin)
		mat.set_shader_parameter("fog_end", we.environment.fog_depth_end)
		mat.set_shader_parameter("sky_color", (we.environment.sky.sky_material as ShaderMaterial).get_shader_parameter("horizon"))
	return mat

static func _mesh(node: Node3D, title: String, kind: Mesh.PrimitiveType, part: Array, mat: Material, normals: Variant = null, uv2: Variant = null) -> void:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = part[0]
	arrays[Mesh.ARRAY_TEX_UV] = part[1]
	if part.size() > 2:
		arrays[Mesh.ARRAY_COLOR] = part[2]
	if normals == null:
		var up := PackedVector3Array()
		up.resize((part[0] as PackedVector3Array).size())
		up.fill(Vector3.UP)
		normals = up
	arrays[Mesh.ARRAY_NORMAL] = normals
	if uv2 != null:
		arrays[Mesh.ARRAY_TEX_UV2] = uv2
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(kind, arrays)
	mesh.surface_set_material(0, mat)
	var mi := MeshInstance3D.new()
	mi.name = title
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(mi)

# ---- ground, road and tracks
# The same ground shader and the same painter as inside, with a small map of its own that says where the road and the ballast go on.
# The pictures lie by world position, so there is no seam where the two grounds meet; past the map its last pixels simply go on.
static func _ground(node: Node3D, cfg: Dictionary) -> void:
	var g: Dictionary = cfg["ground"]
	var side: Dictionary = cfg["side"]
	var x0 := float(g["x0"])
	var x1 := float(side["edgeX"]) + float(g["deep"])
	var rects := [Rect2(x0, side["z0"], x1 - x0, float(side["z1"]) - float(side["z0"]))]
	var woods := []
	var from := float(side["z0"])
	for gap in side["gaps"]:
		var m := float(g["deep"])
		rects.append(Rect2(x1, float(gap["z0"]) - m, float(gap["x1"]) + m - x1, float(gap["z1"]) - float(gap["z0"]) + 2.0 * m))
		woods.append({"kind": "thicket", "rect": {"x0": x0 + 1.0, "x1": 400.0, "z0": from, "z1": float(gap["z0"]) + 1.0}})
		from = float(gap["z1"]) - 1.0
	woods.append({"kind": "thicket", "rect": {"x0": x0 + 1.0, "x1": 400.0, "z0": from, "z1": side["z1"]}})
	var tracks := []
	for id: String in cfg["tracks"]["z"]:
		for z: float in cfg["tracks"]["z"][id]:
			tracks.append({"pts": [{"x": 60.0, "z": z}, {"x": 400.0, "z": z}]})
	var numbers := GameData.load_data("depot6/ground")
	var mg := float(numbers["margin"])
	var area := {"minX": float(g["mapX0"]) + mg, "maxX": float(g["mapX1"]) - mg, "minZ": float(side["z0"]) + mg, "maxZ": float(side["z1"]) - mg}
	var road := {"id": "forest", "w": g["roadW"], "pts": [[60.0, g["roadZ"]], [400.0, g["roadZ"]]]}
	var out := Depot6GroundMap.build({"ITEMS": []}, {"MAP": area, "TRACKS": tracks}, {"AREAS": woods, "ROADS": [road], "PATHS": [], "FENCES": []}, numbers)
	var mat := Depot6GroundMap.material().duplicate() as ShaderMaterial
	for k: String in Depot6GroundMap.KINDS:
		mat.set_shader_parameter("map_" + k, ImageTexture.create_from_image(out["images"][k]))
	mat.set_shader_parameter("map_rect", out["rect"])
	mat.set_shader_parameter("map_on", 1.0)
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	for r: Rect2 in rects:
		_flat(v, r, 0.0)
	# the road between the turning place at the loco shed and the edge of the old ground: a thin strip on top of it, as the roads inside
	var gap_road: Dictionary = side["gaps"][0]
	_flat(v, Rect2(g["roadFrom"], gap_road["z0"], x0 - float(g["roadFrom"]), float(gap_road["z1"]) - float(gap_road["z0"])), float(g["roadTop"]))
	uv.resize(v.size())
	_mesh(node, "Ground", Mesh.PRIMITIVE_TRIANGLES, [v, uv], mat)

static func _flat(v: PackedVector3Array, r: Rect2, y: float) -> void:
	var a := Vector3(r.position.x, y, r.position.y)
	var b := Vector3(r.end.x, y, r.position.y)
	var c := Vector3(r.end.x, y, r.end.y)
	var d := Vector3(r.position.x, y, r.end.y)
	v.append_array([a, b, c, a, c, d])

static func _tracks(node: Node3D, cfg: Dictionary) -> void:
	var t: Dictionary = cfg["tracks"]
	var tc: Dictionary = GameData.load_data("depot6/shells")["tracks"]
	var tm := Depot6TrackMesh.new()
	for gap: String in t["z"]:
		for z: float in t["z"][gap]:
			Depot6TrackMesh.begin_track(String(t["ids"][str(z).trim_suffix(".0")]))
			var a := Vector2(t["from"], z)
			var b := Vector2(t["to"][gap], z)
			tm.ballast(a, b, float(tc["ballastW"]), float(tc["ballastTop"]))
			for sg: float in [1.0, -1.0]:
				tm.rail(a, b, sg * float(tc["gauge"]) * 0.5, float(tc["railW"]), float(tc["railY0"]), float(tc["railTop"]))
			var x := a.x + float(tc["sleeperStep"]) * 0.5
			while x < float(t["sleepersTo"]):  # farther out the fog has eaten them
				tm.sleeper(Vector2(x, z), Vector2.RIGHT, float(tc["sleeperT"]) * 0.5, float(tc["sleeperL"]) * 0.5, float(tc["sleeperY0"]), float(tc["sleeperY1"]))
				x += float(tc["sleeperStep"])
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	for key in tm._b:  # one mesh for all of them, not one per 40 m
		v.append_array(tm._b[key]["v"])
		n.append_array(tm._b[key]["n"])
		uv.append_array(tm._b[key]["uv"])
		uv2.append_array(tm._b[key]["uv2"])
	_mesh(node, "Tracks", Mesh.PRIMITIVE_TRIANGLES, [v, uv], Depot6TrackMesh.material(), n, uv2)

# ---- the wood
# The edge of the wood as one line from south to north, in and out of every gap: [from, to, direction into the wood].
static func edge(side: Dictionary) -> Array:
	var x := float(side["edgeX"])
	var out := []
	var at := Vector2(x, side["z0"])
	for g in side["gaps"]:
		var p := Vector2(x, g["z0"])
		var q := Vector2(g["x1"], g["z0"])
		var r := Vector2(g["x1"], g["z1"])
		var s := Vector2(x, g["z1"])
		out.append([at, p, Vector2.RIGHT])
		out.append([p, q, Vector2.UP])  # the south side of a gap: the wood lies towards -z
		out.append([q, r, Vector2.RIGHT])
		out.append([s, r, Vector2.DOWN])
		at = s
	out.append([at, Vector2(x, side["z1"]), Vector2.RIGHT])
	return out

static func _in_gap(p: Vector2, side: Dictionary) -> bool:
	if p.x < float(side["edgeX"]) - 1.5:
		return true
	for g in side["gaps"]:
		if p.y > float(g["z0"]) and p.y < float(g["z1"]) and p.x < float(g["x1"]):
			return true
	return false

static func _forest(cards: Cards, cfg: Dictionary, rng: RandomNumberGenerator) -> void:
	var f: Dictionary = cfg["forest"]
	var side: Dictionary = cfg["side"]
	var old_tracks := []
	for t in GameData.load_data("depot6/tracks")["TRACKS"]:
		if float(t["pts"][-1]["x"]) > float(side["edgeX"]) or float(t["pts"][0]["x"]) > float(side["edgeX"]):
			old_tracks.append(float(t["pts"][-1]["z"]))
	var last := -1
	for s in edge(side):
		var a: Vector2 = s[0]
		var b: Vector2 = s[1]
		var into: Vector2 = s[2]
		var d := (b - a).normalized()
		for row in f["rows"]:
			var deep := float(row["d"])
			var t := -deep
			while t < a.distance_to(b) + deep:
				var p := a + d * (t + rng.randf_range(-1.0, 1.0) * float(f["jitter"])) + into * (deep + rng.randf() * float(f["jitter"]))
				var kind := _pick(f["kinds"], rng, last)
				var h := rng.randf_range(kind["h"][0], kind["h"][1])
				var yaw := rng.randf_range(-1.0, 1.0) * float(f["turn"])
				var c := Color(rng.randf(), 0.0, 0.0, rng.randf())
				var mirror := rng.randf() < 0.5
				t += float(row["step"]) * rng.randf_range(0.75, 1.25)
				if _in_gap(p, side) or (p.x < 114.0 and old_tracks.any(func(z: float) -> bool: return absf(z - p.y) < float(f["trackClear"]))):
					continue
				last = int(kind["tile"])
				var px := Rect2(Vector2(last % 5, last / 5) * TREE, TREE)
				for k in (2 if row["cross"] else 1):
					_card(cards, p, d.rotated(yaw + k * PI * 0.5), h * 0.5, h, px, c, mirror)
		var th: Dictionary = f["thicket"]
		for deep: float in th["d"]:
			_band(cards, side, a - d * deep, b + d * deep, into * deep, [th["w"], th["w"]], th, 1.0, rng)
		var br: Dictionary = f["brush"]
		_band(cards, side, a, b, into * float(br["d"]), br["w"], br, 0.75, rng)

static func _pick(kinds: Array, rng: RandomNumberGenerator, not_tile: int) -> Dictionary:
	for i in 8:  # never the same picture twice in a row
		var roll := rng.randf()
		for k in kinds:
			roll -= float(k["share"])
			if roll <= 0.0:
				if int(k["tile"]) == not_tile:
					break
				return k
	return kinds[0]

# Overlapping cards of thicket along a line; each shows its own stretch (share of the width) of the picture.
static func _band(cards: Cards, side: Dictionary, a: Vector2, b: Vector2, off: Vector2, w: Array, n: Dictionary, high: float, rng: RandomNumberGenerator) -> void:
	var d := (b - a).normalized()
	var t := 0.0
	var share := float(n["share"])
	while t < a.distance_to(b):
		var width := rng.randf_range(w[0], w[1])
		var p := a + d * t + off
		var h := rng.randf_range(n["h"][0], n["h"][1])
		var from := rng.randf() * (1.0 - share)
		var c := Color(rng.randf() * 0.5, 0.0, 0.0, rng.randf())
		var yaw := rng.randf_range(-0.12, 0.12)
		var mirror := rng.randf() < 0.5
		t += float(n["step"])
		if high >= 1.0 and (_in_gap(p - d * width * 0.45, side) or _in_gap(p + d * width * 0.45, side)):
			continue
		var px := Rect2(THICKET.position + Vector2(THICKET.size.x * from, 0.0), Vector2(THICKET.size.x * share, THICKET.size.y))
		_card(cards, p, d.rotated(yaw), width * 0.5, h, px, c, mirror)

static func _card(cards: Cards, p: Vector2, d: Vector2, half: float, h: float, px: Rect2, c: Color, mirror: bool) -> void:
	var a := Vector3(p.x - d.x * half, -0.05, p.y - d.y * half)
	var b := Vector3(p.x + d.x * half, -0.05, p.y + d.y * half)
	cards.quad(a, b, Vector3(0, h, 0), px, c, mirror)

# ---- above the tree tops
static func _above(cards: Cards, n: Dictionary) -> void:
	var ch: Dictionary = n["chimney"]
	var at := Vector3(ch["at"][0], 0, ch["at"][1])
	var top := Vector3(0, ch["h"], 0)
	for i in 8:
		var a0 := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 8.0)
		var a1 := Vector3.RIGHT.rotated(Vector3.UP, TAU * (i + 1) / 8.0)
		var lit := 0.25 + 0.5 * clampf((a0 + a1).normalized().dot(Depot6Moon.direction()), 0.0, 1.0)  # the side of the moon is a little lighter
		var px := Rect2(CONCRETE.position + Vector2(i % 4 * 4, 0), Vector2(4, CONCRETE.size.y))
		var c := Color(lit, ch["haze"], 0.0, 0.0)
		var steps := 4
		for k in steps:  # it narrows upwards
			var y0 := float(k) / steps
			var y1 := float(k + 1) / steps
			var r0 := lerpf(ch["r0"], ch["r1"], y0)
			var r1 := lerpf(ch["r0"], ch["r1"], y1)
			_slab(cards, at + top * y0 + a0 * r0, at + top * y0 + a1 * r0, at + top * y1 + a1 * r1, at + top * y1 + a0 * r1, Rect2(px.position + Vector2(0, px.size.y * (1.0 - y1)), Vector2(4, px.size.y / steps)), c)
	_lamp(cards, at + top + Vector3(0, 0.5, 0), float(ch["lamp"]), RED_LAMP, 1.0)
	var py: Dictionary = n["pylons"]
	for p in py["at"]:
		for k in 2:
			var d := Vector2.from_angle(float(py["yaw"]) + k * PI * 0.5) * float(py["w"]) * 0.5
			var foot := Vector3(p[0], 0, p[1])
			cards.quad(foot - Vector3(d.x, 0, d.y), foot + Vector3(d.x, 0, d.y), Vector3(0, py["h"], 0), PYLON, Color(0.2, py["haze"], 0, 0), false, true)
	var far: Dictionary = n["far"]
	var step := rad_to_deg(float(far["w"]) / float(far["r"])) * 0.96
	var g := float(far["from"])
	var i := 0
	while g < float(far["to"]):
		var p0 := _arc(far, g)
		var p1 := _arc(far, g + step * 1.05)
		cards.quad(p0, p1, Vector3(0, float(far["h"]) * (0.85 + 0.3 * fposmod(i * 0.618, 1.0)), 0), FAR, Color(0.4, far["haze"], 0, 0), i % 2 == 1, true)
		g += step
		i += 1
	for l in far["lights"]:
		_lamp(cards, _arc(far, l[0]) * Vector3(0.98, 0, 0.98) + Vector3(0, l[1], 0), 3.2, WARM_LAMP, 0.35)

static func _arc(far: Dictionary, degrees: float) -> Vector3:
	var a := deg_to_rad(degrees)
	return Vector3(float(far["c"][0]) + cos(a) * float(far["r"]), far["y"], float(far["c"][1]) + sin(a) * float(far["r"]))

static func _lamp(cards: Cards, p: Vector3, size: float, px: Rect2, strength: float) -> void:
	for d: Vector3 in [Vector3(size * 0.5, 0, 0), Vector3(0, 0, size * 0.5)]:
		cards.quad(p - d, p + d, Vector3(0, size, 0), px, Color(strength, 0, 1, 0), false, true)

static func _slab(cards: Cards, a: Vector3, b: Vector3, c: Vector3, d: Vector3, px: Rect2, col: Color) -> void:
	cards.quad(a, b, Vector3.ZERO, px, col, false, true)
	var v: PackedVector3Array = cards.parts[Vector2i(9999, 0)][0]
	var n := v.size()
	v[n - 4] = c
	v[n - 2] = c
	v[n - 1] = d

static func _wires(py: Dictionary) -> Array:
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var col := PackedColorArray()
	var d := Vector2.from_angle(float(py["yaw"])) * float(py["w"])
	for i in range(1, (py["at"] as Array).size()):
		var a := Vector3(py["at"][i - 1][0], 0, py["at"][i - 1][1])
		var b := Vector3(py["at"][i][0], 0, py["at"][i][1])
		for arm in PYLON_ARMS:
			for sg: float in [-1.0, 1.0]:
				var off := Vector3(d.x * arm[1] * sg, float(py["h"]) * arm[0] - 1.4, d.y * arm[1] * sg)
				for k in 8:
					for t: float in [k / 8.0, (k + 1) / 8.0]:
						v.append(a.lerp(b, t) + off - Vector3(0, float(py["sag"]) * 4.0 * t * (1.0 - t), 0))
						uv.append(STEEL.get_center() / 512.0)
						col.append(Color(0.2, py["haze"], 0, 0))
	return [v, uv, col]
