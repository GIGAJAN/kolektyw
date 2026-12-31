# The dark wood that closes the view round an outdoor place (#854; first used by the farm sample, meant for the night car park #860 too):
#   DarkEdge.build(parent, cfg, environment)      # adds the node "DarkEdge" with one mesh; no colliders, no lights, no shadows
# cfg: line [[x, z], ...] = the edge of the wood, the trees stand to the LEFT of the way you walk along it; seed, tall, rows, jitter, turn, kinds,
# thicket, brush, shader, dry, far (see _far; far.blocks: see _blocks) (see data/pgr/sample.json "edge"); optional gaps [[x0, x1, z0, z1], ...] = nothing grows there (a road, #855). The method, the shader and the picture are those of depot 6 (#746,
# scripts/depot6/depot6_surroundings.gd), without what is tied to the depot's four sides, tracks and roads.
# Optional day (#996): by daylight the closed black undergrowth ("brush") shows its cut ends, so between day.hours another mesh stands in its place: the
# same trees, but shrubs and tufts of dead grass with ragged ends and feet. Whoever moves the clock calls at_hour(); without "day" nothing changes.
# Optional day.close (#1189), where you can walk and ride right up to the wood: no card reaches out over the way (dark_edge_clear.gd), and the single plants
# stand there at night too, light enough for the torch (day.close.lift), with the closed black brush only behind them (day.close.brush_d).
class_name DarkEdge
extends RefCounted

const Pal := preload("res://scripts/palette.gd")
const Clear := preload("res://scripts/outdoor/dark_edge_clear.gd")
const SHEET := "res://textures/photo/forest_sheet.png"  # tools/bake_forest_sheet.py
const DAY_SHEET := "res://textures/photo/forest_sheet_day.png"  # the same and the undergrowth of the day
const TREE := Vector2(96, 192)
const THICKET := Rect2(0, 384, 256, 128)
const PYLON := Rect2(448, 384, 64, 128)
const CONCRETE := Rect2(480, 0, 16, 384)
const DAY_TILES := [Rect2(288, 448, 80, 64), Rect2(368, 448, 80, 64), Rect2(256, 464, 32, 24), Rect2(256, 488, 32, 24)]  # two shrubs, two tufts

static func build(parent: Node3D, cfg: Dictionary, env: Environment) -> Node3D:
	var node := Node3D.new()
	node.name = "DarkEdge"
	parent.add_child(node)
	var line: Array = cfg["line"]
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/forest_wall.gdshader")
	var close: bool = cfg.get("day", {}).has("close")
	mat.set_shader_parameter("sheet", load(DAY_SHEET if close else SHEET))
	for k: String in cfg["shader"]:
		mat.set_shader_parameter(k, float(cfg["shader"][k]))
	mat.set_shader_parameter("dry_color", (Pal.new().get_script() as GDScript).get_script_constant_map()[String(cfg["dry"])])
	if env != null:  # it stands in the fog and under the sky of the place
		mat.set_shader_parameter("fog_color", env.fog_light_color)
		mat.set_shader_parameter("fog_begin", env.fog_depth_begin)
		mat.set_shader_parameter("fog_end", env.fog_depth_end)
		mat.set_shader_parameter("sky_color", (env.sky.sky_material as ShaderMaterial).get_shader_parameter("horizon"))
	var mi := MeshInstance3D.new()
	mi.name = "Wood"
	mi.mesh = _wood_mesh(cfg, false)
	if cfg.has("day"):
		mi.set_meta("night_mesh", mi.mesh)
		mi.set_meta("day_mesh", _wood_mesh(cfg, true))
		mi.set_meta("day_hours", cfg["day"]["hours"])
		mi.set_meta("night_sheet", DAY_SHEET if close else SHEET)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(mi)
	if cfg.get("far", {}).has("blocks"):
		_blocks(node, cfg["far"]["blocks"], line, mat)
	return node

# One mesh, so one draw call at any hour. By day the brush is still rolled, but thrown away: every tree must stand where it stands at night.
static func _wood_mesh(cfg: Dictionary, by_day: bool) -> ArrayMesh:
	var line: Array = cfg["line"]
	var rng := RandomNumberGenerator.new()
	rng.seed = int(cfg["seed"])
	var day_rng := RandomNumberGenerator.new()
	day_rng.seed = int(cfg["seed"]) + 1
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var brush := st
	if by_day:
		brush = SurfaceTool.new()
		brush.begin(Mesh.PRIMITIVE_TRIANGLES)
	var near: Dictionary = cfg.get("day", {}).get("close", {})
	var clear: Clear = null if near.is_empty() else Clear.new(line, near)
	var torn := day_rng if by_day or clear != null else null
	var last := -1
	for i in line.size() - 1:
		var a := Vector2(line[i][0], line[i][1])
		var b := Vector2(line[i + 1][0], line[i + 1][1])
		var d := (b - a).normalized()
		var into := Vector2(d.y, -d.x)  # left of the way along the line
		var in0 := _corner(line, i)      # at a corner the inner rows run on behind the first piece...
		var in1 := _corner(line, i + 1)  # ...or stop short of it, where the edge turns into the wood (a clearing, #828)
		for row in cfg["rows"]:
			var deep := float(row["d"])
			var t := -deep * in0 if i > 0 else 0.0
			while t < a.distance_to(b) + deep * in1:
				var p := a + d * (t + rng.randf_range(-1.0, 1.0) * float(cfg["jitter"])) + into * (deep + rng.randf() * float(cfg["jitter"]))
				var kind := _pick(cfg["kinds"], rng, last)
				last = int(kind["tile"])
				var h := rng.randf_range(kind["h"][0], kind["h"][1]) * _tall(cfg, p)
				var px := Rect2(Vector2(last % 5, last / 5) * TREE, TREE)
				var yaw := rng.randf_range(-1.0, 1.0) * float(cfg["turn"])
				var c := Color(rng.randf(), 0.0, 0.0, rng.randf())
				var mirror := rng.randf() < 0.5
				if clear != null:
					p = clear.stand(p, into)
					if not by_day and row == cfg["rows"][0]:
						c.b = float(near["lift"][0])  # the feet of the first trees catch the torch
				for k in (0 if _in_gap(cfg, p) else 2 if row["cross"] else 1):
					var way := d.rotated(yaw + k * PI * 0.5)
					if clear == null:
						_card(st, p, way, h * 0.5, h, px, c, mirror)
					else:
						_clear_card(st, clear, p, way if k > 0 else clear.turned(p, way, d, h * 0.5), h * 0.5, h, px, c, mirror, day_rng)
				t += float(row["step"]) * rng.randf_range(0.75, 1.25)
		var th: Dictionary = cfg["thicket"]
		for deep: float in th["d"]:
			_band(st, cfg, a - d * deep * in0, b + d * deep * in1, into * deep, th, rng, torn, clear, float(near.get("thicket_deep", 0.0)))
		_band(brush, cfg, a, b, into * float(near.get("brush_d", cfg["brush"]["d"])), cfg["brush"], rng, torn if clear != null else null, clear, float(near.get("brush_deep", 0.0)))
		if by_day or clear != null:
			_day_brush(st, cfg, a, b, into, day_rng, clear, -1.0 if by_day else float(near["lift"][1]))
	if cfg.has("far"):
		_far(st, cfg["far"], line)
	return st.commit()

# The undergrowth by day, row by row: single plants of random size, close enough to overlap, none of them with a straight side or foot.
static func _day_brush(st: SurfaceTool, cfg: Dictionary, a: Vector2, b: Vector2, into: Vector2, rng: RandomNumberGenerator, clear: Clear, lift: float) -> void:
	var d := (b - a).normalized()
	for row: Dictionary in cfg["day"]["rows"]:
		var t := rng.randf() * float(row["step"])
		while t < a.distance_to(b):
			var p := a + d * t + into * (float(row["d"]) + rng.randf_range(-1.0, 1.0) * float(row["jitter"]))
			var px: Rect2 = DAY_TILES[int(row["tiles"][rng.randi() % (row["tiles"] as Array).size()])]
			var half := rng.randf_range(row["w"][0], row["w"][1]) * 0.5
			var h := rng.randf_range(row["h"][0], row["h"][1])
			var c := Color(rng.randf_range(0.4, 1.0), cfg["day"]["haze"], 0.0, rng.randf() * 0.3)
			var turn := rng.randf_range(-1.0, 1.0) * float(row["turn"])
			var mirror := rng.randf() < 0.5
			if lift >= 0.0:  # by night: no haze, and paler than the trees behind
				c.g = 0.0
				c.b = lift
			if not _in_gap(cfg, p):
				if clear == null:
					_card(st, p, d.rotated(turn), half, h, px, c, mirror)
				else:  # a plant is moved back, never cut
					var way := d.rotated(turn)
					for i in 60:
						if clear.reach(p, way, half) == Vector2(half, half):
							_card(st, p, way, half, h, px, c, mirror)
							break
						p += into * 0.1
			t += float(row["step"]) * rng.randf_range(0.6, 1.4)

# Day or night undergrowth under the wood of this place (#996); nothing happens where the edge has no "day".
static func at_hour(place: Node, hour: float) -> void:
	var mi := place.get_node("DarkEdge/Wood") as MeshInstance3D
	if mi.has_meta("day_mesh"):
		var hours: Array = mi.get_meta("day_hours")
		var day := hour >= float(hours[0]) and hour < float(hours[1])
		mi.mesh = mi.get_meta("day_mesh" if day else "night_mesh")
		(mi.material_override as ShaderMaterial).set_shader_parameter("sheet", load(DAY_SHEET if day else String(mi.get_meta("night_sheet"))))

# Far panel blocks (#860): flat cards behind the wood, in the wood's own shader with a picture of their own (512 x 512: the walls in the upper half, only
# the lit windows in the same places of the lower half). list: tile, at [x, z], w, h in metres, turn = degrees off facing the middle of the edge.
const BLOCK_TILES := [Rect2(0, 4, 300, 68), Rect2(0, 84, 300, 136), Rect2(312, 4, 100, 216)]
static func _blocks(node: Node3D, n: Dictionary, line: Array, wood: ShaderMaterial) -> void:
	var mid := Vector2.ZERO
	for p: Array in line:
		mid += Vector2(p[0], p[1]) / line.size()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for b: Dictionary in n["list"]:
		var at := Vector2(b["at"][0], b["at"][1])
		var px: Rect2 = BLOCK_TILES[int(b["tile"])]
		var d := (at - mid).orthogonal().normalized().rotated(deg_to_rad(float(b.get("turn", 0.0))))
		_card(st, at, d, float(b["w"]) * 0.5, float(b["h"]), px, Color(0.5, n["haze"], 0.0, 0.0), false)
		px.position.y += 256.0
		_card(st, at - (at - mid).normalized() * 0.4, d, float(b["w"]) * 0.5, float(b["h"]), px, Color(n["glow"], 0.0, 1.0, 0.0), false)
	var mat := wood.duplicate() as ShaderMaterial
	mat.set_shader_parameter("sheet", load(String(n["sheet"])))
	mat.set_shader_parameter("tone_spread", 0.0)  # one house, one tone
	var mi := MeshInstance3D.new()
	mi.name = "Blocks"
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(mi)

# How far the rows reach past a corner, in depths of the row: 1 at a sharp corner, less at a gentle bend, below 0 where the line turns left.
static func _corner(line: Array, i: int) -> float:
	if i == 0 or i == line.size() - 1:
		return 1.0
	var a := Vector2(line[i][0], line[i][1]) - Vector2(line[i - 1][0], line[i - 1][1])
	var b := Vector2(line[i + 1][0], line[i + 1][1]) - Vector2(line[i][0], line[i][1])
	var turned := a.angle_to(b)
	return 1.0 if turned > PI / 3.0 else tan(turned * 0.5)

# What shows over the tree tops, as flat dark cards from the same picture: one chimney, pylons. haze: 0 = fog, 1 = the sky at the horizon.
static func _far(st: SurfaceTool, n: Dictionary, line: Array) -> void:
	var mid := Vector2.ZERO
	for p: Array in line:
		mid += Vector2(p[0], p[1]) / line.size()
	if n.has("chimney"):
		var c: Dictionary = n["chimney"]
		var at := Vector2(c["at"][0], c["at"][1])
		_card(st, at, (at - mid).orthogonal().normalized(), float(c["w"][0]), float(c["h"]), CONCRETE, Color(0.2, n["haze"], 0.0, 0.0), false, float(c["w"][1]))
	for q: Array in n.get("pylons", []):
		var at := Vector2(q[0], q[1])
		_card(st, at, (at - mid).orthogonal().normalized().rotated(0.35), float(q[3]) * 0.5, q[2], PYLON, Color(0.2, n["haze"], 0.0, 0.0), false)

# The tree tops rise and fall slowly along the edge.
static func _tall(cfg: Dictionary, p: Vector2) -> float:
	var s := p.x + p.y * 0.7 + float(cfg["seed"]) * 7.0
	return float(cfg["tall"]) * (1.0 + 0.16 * (0.6 * sin(s / 13.0) + 0.4 * sin(s / 5.3 + 1.0)))

static func _pick(kinds: Array, rng: RandomNumberGenerator, not_tile: int) -> Dictionary:
	for i in 8:  # never the same picture twice in a row
		var roll := rng.randf()
		for k: Dictionary in kinds:
			roll -= float(k["share"])
			if roll <= 0.0:
				if int(k["tile"]) != not_tile:
					return k
				break
	return kinds[0]

# Overlapping cards of undergrowth along a line; each shows its own stretch of the picture.
static func _band(st: SurfaceTool, cfg: Dictionary, a: Vector2, b: Vector2, off: Vector2, n: Dictionary, rng: RandomNumberGenerator, torn: RandomNumberGenerator = null, clear: Clear = null, deep := 0.0) -> void:
	var d := (b - a).normalized()
	var share := float(n["share"])
	var t := 0.0
	while t < a.distance_to(b):
		var p := a + d * t + off
		if _in_gap(cfg, p):
			t += float(n["step"])
			continue
		var px := Rect2(THICKET.position + Vector2(THICKET.size.x * rng.randf() * (1.0 - share), 0.0), Vector2(THICKET.size.x * share, THICKET.size.y))
		var way := d.rotated(rng.randf_range(-0.12, 0.12))
		var half := float(n["w"]) * rng.randf_range(0.4, 0.62)
		var h := rng.randf_range(n["h"][0], n["h"][1]) * _tall(cfg, p)
		var c := Color(rng.randf() * 0.5, 0.0, 0.0, rng.randf())
		var mirror := rng.randf() < 0.5
		if clear == null:
			_card(st, p, way, half, h, px, c, mirror, -1.0, torn)
		else:
			p = clear.stand(p, off.normalized(), deep)
			_clear_card(st, clear, p, clear.turned(p, way, d, half, deep), half, h, px, c, mirror, torn, true, deep)
		t += float(n["step"])

static func _in_gap(cfg: Dictionary, p: Vector2) -> bool:
	for g: Array in cfg.get("gaps", []):
		if p.x > g[0] and p.x < g[1] and p.y > g[2] and p.y < g[3]:
			return true
	return false

static func _card(st: SurfaceTool, p: Vector2, d: Vector2, half: float, h: float, px: Rect2, c: Color, mirror: bool, top := -1.0, torn: RandomNumberGenerator = null) -> void:
	var u0 := (px.end.x if mirror else px.position.x) / 512.0
	var u1 := (px.position.x if mirror else px.end.x) / 512.0
	var a := Vector3(p.x - d.x * half, -0.05, p.y - d.y * half)
	var b := Vector3(p.x + d.x * half, -0.05, p.y + d.y * half)
	var up := Vector3(0, h, 0)
	if torn != null:
		_torn_card(st, a, b, up, px, u0, u1, c, torn)
		return
	var in_by := 0.0 if top < 0.0 else half - top  # a chimney narrows to its top
	var side := Vector3(d.x, 0, d.y) * in_by
	var v := [a, b, b + up - side, a + up + side]
	var uv := [Vector2(u0, px.end.y / 512.0), Vector2(u1, px.end.y / 512.0), Vector2(u1, px.position.y / 512.0), Vector2(u0, px.position.y / 512.0)]
	for i: int in [0, 1, 2, 0, 2, 3]:
		st.set_color(c)
		st.set_normal(Vector3.UP)
		st.set_uv(uv[i])
		st.add_vertex(v[i])

# The same card with both sides cut like the outline of a spruce, boughs out and in, narrower to the top: by day a straight side shows (#996).
const BOUGHS := [0.0, 0.1, 0.17, 0.3, 0.36, 0.52, 0.58, 0.75, 0.81, 1.0]
static func _torn_card(st: SurfaceTool, a: Vector3, b: Vector3, up: Vector3, px: Rect2, u0: float, u1: float, c: Color, rng: RandomNumberGenerator) -> void:
	var rows: Array = []
	for i in BOUGHS.size():
		var y: float = BOUGHS[i]
		var cut := [0.0, 0.0]
		for s in 2:
			cut[s] = y * 0.2 + (rng.randf_range(0.0, 0.05) if i % 2 == 0 else rng.randf_range(0.08, 0.22))
		rows.append([cut[0], 1.0 - cut[1], y])
	_ragged(st, a, b, up, px, u0, u1, c, rows)

# A card that may be cut on either side where it would reach out over open ground: the cut runs in and out like boughs. all = tear also the ends that fit.
static func _clear_card(st: SurfaceTool, clear: Clear, p: Vector2, d: Vector2, half: float, h: float, px: Rect2, c: Color, mirror: bool, rng: RandomNumberGenerator, all := false, deep := 0.0) -> void:
	var r := clear.reach(p, d, half, deep)
	if r.x + r.y < 0.6:
		return
	if not all and r == Vector2(half, half):
		_card(st, p, d, half, h, px, c, mirror)
		return
	var rows: Array = []
	for i in BOUGHS.size():
		var y: float = BOUGHS[i]
		var cut := [0.0, 0.0]
		for s in 2:
			var tooth := (rng.randf_range(0.0, 0.05) if i % 2 == 0 else rng.randf_range(0.08, 0.22)) if all or r[s] < half else 0.0
			cut[s] = (half - r[s]) / (half * 2.0) + (r.x + r.y) / (half * 2.0) * (tooth + (y * 0.2 if all else 0.0))
		rows.append([cut[0], 1.0 - cut[1], y])
	var a := Vector3(p.x - d.x * half, -0.05, p.y - d.y * half)
	var b := Vector3(p.x + d.x * half, -0.05, p.y + d.y * half)
	_ragged(st, a, b, Vector3(0, h, 0), px, (px.end.x if mirror else px.position.x) / 512.0, (px.position.x if mirror else px.end.x) / 512.0, c, rows)

static func _ragged(st: SurfaceTool, a: Vector3, b: Vector3, up: Vector3, px: Rect2, u0: float, u1: float, c: Color, rows: Array) -> void:
	for i in rows.size() - 1:
		var lo: Array = rows[i]
		var hi: Array = rows[i + 1]
		for q: Array in [[lo[0], lo[2]], [lo[1], lo[2]], [hi[1], hi[2]], [lo[0], lo[2]], [hi[1], hi[2]], [hi[0], hi[2]]]:
			st.set_color(c)
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(lerpf(u0, u1, q[0]), (px.end.y - px.size.y * float(q[1])) / 512.0))
			st.add_vertex(a.lerp(b, q[0]) + up * float(q[1]))
