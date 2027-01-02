# The dark wood that closes the view round an outdoor place (#854; first used by the farm sample, meant for the night car park #860 too):
#   DarkEdge.build(parent, cfg, environment)      # adds the node "DarkEdge" with one mesh; no colliders, no lights, no shadows
# cfg: line [[x, z], ...] = the edge of the wood, the trees stand to the LEFT of the way you walk along it; seed, tall, rows, jitter, turn, kinds,
# thicket, brush, shader, dry, far (see _far; far.blocks: see _blocks) (see data/pgr/sample.json "edge"); optional gaps [[x0, x1, z0, z1], ...] = nothing grows there (a road, #855). The method, the shader and the picture are those of depot 6 (#746,
# scripts/depot6/depot6_surroundings.gd), without what is tied to the depot's four sides, tracks and roads.
# Optional day (#996): by daylight the closed black undergrowth ("brush") shows its cut ends, so between day.hours another mesh stands in its place: the
# same trees, but shrubs and tufts of dead grass with ragged ends and feet. Whoever moves the clock calls at_hour(); without "day" nothing changes.
# Optional day.close (#1189), where you can walk and ride right up to the wood: no card reaches out over the way (dark_edge_clear.gd), and the single plants
# stand there at night too, light enough for the torch (day.close.lift), with the closed black brush only behind them (day.close.brush_d).
# What stands within a few steps of you there is fine enough for it: day.rows with "near" and the first trees come from a picture several times as fine
# (NEAR_SHEET), the feet of those trees are round stems with real bark, and thin birches lean out between them (day.close.birch).
# Optional more (#1189, needs day.close): a road cut into the wood (wood_line.gd). What stood in its way is left out, nothing else moves (wood_growth.gd),
# and both its sides get a wood of their own, the node "WoodMore" (more.wood: a seed, and whatever differs from the cfg round it).
class_name DarkEdge
extends RefCounted

const Pal := preload("res://scripts/palette.gd")
const Clear := preload("res://scripts/outdoor/dark_edge_clear.gd")
const WoodLine := preload("res://scripts/outdoor/wood_line.gd")
const Growth := preload("res://scripts/outdoor/wood_growth.gd")
const Limbs := preload("res://scripts/outdoor/wood_limbs.gd")
const SHEET := "res://textures/photo/forest_sheet.png"  # tools/bake_forest_sheet.py
const DAY_SHEET := "res://textures/photo/forest_sheet_day.png"  # the same and the undergrowth of the day
const NEAR_SHEET := "res://textures/photo/forest_sheet_near.png"  # 1024 x 512, so its x counts half in the rects below
const BARK := "res://textures/photo/growth_bark.png"  # tools/bake_photo_old.py
const NEAR_TREES := [0, 1, 1, 0, 2, 3, 3, 4, 3, 2]  # which of its five trees stands in for each of the ten
const STEMS := [[0.30, -0.003, -0.034, 0.44, 0.0], [0.30, -0.003, 0.016, 0.40, 0.0], [0.30, 0.0, -0.003, 0.32, 0.0], [0.12, 0.031, 0.025, 0.12, 2.8], [0.18, 0.023, -0.010, 0.18, 1.6]]
# of those five: the round stem's height, where it stands and ends beside the middle, where the second card of a pair begins; in shares of the tree. Last: so many
# metres deeper it stands, because it forks low and its boughs are only a picture
const STEM_THICK := 0.028  # half of its foot, in shares of the tree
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
	if close:
		mat.set_shader_parameter("near_sheet", load(NEAR_SHEET))
		mat.set_shader_parameter("bark", load(BARK))
	for k: String in cfg["shader"]:
		mat.set_shader_parameter(k, float(cfg["shader"][k]))
	mat.set_shader_parameter("dry_color", (Pal.new().get_script() as GDScript).get_script_constant_map()[String(cfg["dry"])])
	if env != null:  # it stands in the fog and under the sky of the place
		mat.set_shader_parameter("fog_color", env.fog_light_color)
		mat.set_shader_parameter("fog_begin", env.fog_depth_begin)
		mat.set_shader_parameter("fog_end", env.fog_depth_end)
		mat.set_shader_parameter("sky_color", (env.sky.sky_material as ShaderMaterial).get_shader_parameter("horizon"))
	var seen := WoodLine.seen(cfg)
	for title: String in ["Wood", "WoodMore"] if close and cfg.has("more") else ["Wood"]:
		for mi in _wood(title, seen if title == "Wood" else _beside_road(seen), mat, close):
			node.add_child(mi)
	if cfg.get("far", {}).has("blocks"):
		_blocks(node, cfg["far"]["blocks"], line, mat)
	return node

# One mesh, or several along the road (parts = they end at these z), named WoodMore, WoodMore2 and so on.
static func _wood(title: String, cfg: Dictionary, mat: Material, close: bool) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	var night := _wood_mesh(cfg, false)
	var day: Array = _wood_mesh(cfg, true) if cfg.has("day") else []
	for i in night.size():
		var mi := MeshInstance3D.new()
		mi.name = title if i == 0 else title + str(i + 1)
		mi.mesh = night[i]
		if cfg.has("day"):
			mi.set_meta("night_mesh", mi.mesh)
			mi.set_meta("day_mesh", day[i])
			mi.set_meta("day_hours", cfg["day"]["hours"])
			mi.set_meta("night_sheet", DAY_SHEET if close else SHEET)
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		out.append(mi)
	return out

# The same wood along the road edge.more, as a cfg of its own. leave = [x, z, radius]: nothing of it grows there. close, day = what differs in those blocks.
static func _beside_road(cfg: Dictionary) -> Dictionary:
	var out := cfg.duplicate(true)
	var own: Dictionary = (cfg["more"]["wood"] as Dictionary).duplicate(true)
	out["road_line"] = cfg["line"]
	out["line"] = WoodLine.along_road(cfg)
	out.erase("far")
	out["parts"] = own.get("parts", [])
	var near: Dictionary = out["day"]["close"]
	near["spots"] = (near["spots"] as Array) + own["leave"]
	near["planted"] = []
	near.merge(own.get("close", {}), true)
	(out["day"] as Dictionary).merge(own.get("day", {}), true)
	for k: String in own:
		if out.has(k) and k != "day":
			out[k] = own[k]
	return out

# One mesh, so one draw call at any hour (along the road a few: parts). By day the brush is still rolled, but thrown away: every tree must stand where it stands at night.
static func _wood_mesh(cfg: Dictionary, by_day: bool) -> Array[ArrayMesh]:
	var line: Array = cfg["line"]
	var rng := RandomNumberGenerator.new()
	rng.seed = int(cfg["seed"])
	var day_rng := RandomNumberGenerator.new()
	day_rng.seed = int(cfg["seed"]) + 1
	var st := Growth.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var brush := st
	if by_day:
		brush = Growth.new()
		brush.begin(Mesh.PRIMITIVE_TRIANGLES)
	var near: Dictionary = cfg.get("day", {}).get("close", {})
	var beside := cfg.has("road_line")  # the wood along edge.more; the first wood grows as if there were no such road and is cut at the end
	var clear: Clear = null if near.is_empty() else Clear.new(WoodLine.loop({"line": cfg["road_line"], "more": cfg["more"]} if beside else {"line": line}), near)
	if clear != null:
		st.set_uv2(Vector2.ZERO)  # stays set until the next call: whoever changes it sets it back
	var torn := day_rng if by_day or clear != null else null
	var thin := []  # the birches are drawn last, when every trunk stands
	var last := -1
	for i in line.size() - 1:
		var a := Vector2(line[i][0], line[i][1])
		var b := Vector2(line[i + 1][0], line[i + 1][1])
		var d := (b - a).normalized()
		var into := Vector2(d.y, -d.x)  # left of the way along the line
		var in0 := _corner(line, i)      # at a corner the inner rows run on behind the first piece...
		var in1 := _corner(line, i + 1)  # ...or stop short of it, where the edge turns into the wood (a clearing, #828)
		for r_at in (cfg["rows"] as Array).size():
			var row: Dictionary = cfg["rows"][r_at]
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
				st.plant()
				if clear != null:
					p = clear.stand(p, into)
				if clear != null and r_at == 0:
					if not _in_gap(cfg, p):
						_near_tree(st, clear, p, into, d, yaw, h, NEAR_TREES[last], c, mirror, day_rng, near)
					t += float(row["step"]) * rng.randf_range(0.75, 1.25)
					continue
				if clear != null:
					st.set_uv2(Vector2(0, -float(near["haze"][mini(r_at, 2) - 1]) if not by_day else 0.0))
					st.trunks.append(Vector3(p.x, p.y, h * STEM_THICK))
				for k in (0 if _in_gap(cfg, p) else 2 if row["cross"] else 1):
					var way := d.rotated(yaw + k * PI * 0.5)
					if clear == null:
						_card(st, p, way, h * 0.5, h, px, c, mirror)
					else:
						_clear_card(st, clear, p, way if k > 0 else clear.turned(p, way, d, h * 0.5), h * 0.5, h, px, c, mirror, day_rng)
				t += float(row["step"]) * rng.randf_range(0.75, 1.25)
		var th: Dictionary = cfg["thicket"]
		if clear != null:
			st.set_uv2(Vector2(0, -float(near["haze"][1]) if not by_day else 0.0))
		for deep: float in th["d"]:
			_band(st, cfg, a - d * deep * in0, b + d * deep * in1, into * deep, th, rng, torn, clear, float(near.get("thicket_deep", 0.0)))
		if clear != null:
			st.set_uv2(Vector2(0, -float(near["haze"][0]) if not by_day else 0.0))
		_band(brush, cfg, a, b, into * float(near.get("brush_d", cfg["brush"]["d"])), cfg["brush"], rng, torn if clear != null else null, clear, float(near.get("brush_deep", 0.0)))
		if by_day or clear != null:
			_day_brush(st, cfg, a, b, into, day_rng, clear, -1.0 if by_day else float(near["lift"][1]))
		if clear != null:
			thin.append_array(_birches(clear, a, b, into, day_rng, near))
			st.set_uv2(Vector2.ZERO)
	if clear != null:
		_planted(st, cfg, clear, near, by_day)
		_grow_birches(st, clear, thin, near)
		st.set_uv2(Vector2.ZERO)
	if cfg.has("far"):
		st.plant()
		_far(st, cfg["far"], line)
	var out: Array[ArrayMesh] = []
	if beside:
		out = st.in_parts(cfg["parts"])
		out[0].set_meta("birches", st.birches)  # for test/plots_road_test.gd
		out[0].set_meta("trunks", st.trunks)
	else:
		out.append(st.cut_by(cfg, near) if clear != null and cfg.has("more") else st.commit())
	return out

# Single trees and plants that somebody put there by hand (day.close.planted, #1189), with their own dice, so the rest of the wood stays where it stands.
# stem = one of the five near trees, plant = one of the eight plants of the near sheet, bush = a big shrub of the day sheet with a tone of its own;
# y = its foot is so high: twigs growing out of a stem; day = it stands there only by day.
static func _planted(st: Growth, cfg: Dictionary, clear: Clear, near: Dictionary, by_day: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(cfg["seed"]) + 2
	for n: Dictionary in near.get("planted", []):
		st.plant()
		var p := Vector2(n["at"][0], n["at"][1])
		var into := (p - Vector2(near["spots"][0][0], near["spots"][0][1])).normalized()
		var d := into.orthogonal().rotated(deg_to_rad(float(n.get("turn", 0.0))))
		var c := Color(rng.randf_range(0.4, 1.0), 0.0, 0.0, rng.randf() * 0.3)
		var mirror := rng.randf() < 0.5
		if n.has("stem"):
			_near_tree(st, clear, p, into, d, rng.randf_range(-0.3, 0.3), n["h"], int(n["stem"]), c, mirror, rng, near)
			continue
		if n.get("day", false) and not by_day:
			continue
		var small := n.has("plant")
		c.b = float(near["lift"][2 if by_day else 1]) if small else 0.0
		st.set_uv2(Vector2(1.0, n["near"]) if small else Vector2(0, -float(near["haze"][0]) if not by_day else 0.0))
		var half := float(n["w"]) * 0.5
		for i in 60:
			if clear.reach(p, d, half) == Vector2(half, half):
				_card(st, p, d, half, n["h"], Rect2(int(n["plant"]) * 64, 384, 64, 128) if small else DAY_TILES[int(n["bush"])], c, mirror, -1.0, null, float(n.get("y", -0.05)))
				break
			p += into * 0.1

# The undergrowth by day, row by row: single plants of random size, close enough to overlap, none of them with a straight side or foot.
static func _day_brush(st: Growth, cfg: Dictionary, a: Vector2, b: Vector2, into: Vector2, rng: RandomNumberGenerator, clear: Clear, lift: float) -> void:
	var d := (b - a).normalized()
	for row: Dictionary in cfg["day"]["rows"]:
		var t := rng.randf() * float(row["step"])
		while t < a.distance_to(b):
			var p := a + d * t + into * (float(row["d"]) + rng.randf_range(-1.0, 1.0) * float(row["jitter"]))
			var tile := int(row["tiles"][rng.randi() % (row["tiles"] as Array).size()])
			var px: Rect2 = Rect2(tile * 64, 384, 64, 128) if row.has("near") else DAY_TILES[tile]
			if clear != null:
				st.set_uv2(Vector2(1.0, row["near"]) if row.has("near") else Vector2(0, -float(cfg["day"]["close"]["haze"][0]) if lift >= 0.0 else 0.0))
			st.plant()
			var half := rng.randf_range(row["w"][0], row["w"][1]) * 0.5
			var h := rng.randf_range(row["h"][0], row["h"][1])
			var c := Color(rng.randf_range(0.4, 1.0), cfg["day"]["haze"], 0.0, rng.randf() * 0.3)
			var turn := rng.randf_range(-1.0, 1.0) * float(row["turn"])
			var mirror := rng.randf() < 0.5
			if lift >= 0.0:  # by night: no haze, and paler than the trees behind
				c.g = 0.0
				c.b = lift
			elif row.has("near"):  # by day it keeps its own colour too, and the pale sky does not lie on it
				c.g = 0.0
				c.b = float(cfg["day"]["close"]["lift"][2])
			var low := 1.0
			if clear != null:  # a smaller plant, not a squashed one, and no big shrub that would shrink to a pale stub
				low = minf(1.0, clear.low(p, half) / h)
				h *= low
				half *= low
			if not _in_gap(cfg, p) and (low > 0.6 or row.has("near")):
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

# A tree of the first row, which you can stand before: a round stem with bark, and on it the finer picture from where the stem ends.
static func _near_tree(st: Growth, clear: Clear, at: Vector2, into: Vector2, d: Vector2, yaw: float, h: float, tile: int, c: Color, mirror: bool, rng: RandomNumberGenerator, near: Dictionary) -> void:
	var s: Array = STEMS[tile]
	var deep := float(near["stem_deep"])
	var p := clear.stand(at, into, deep + float(s[4]))
	if clear.slack(p, deep) < -0.05:  # where the wood is only a thin tongue there may be no such depth
		p = clear.stand(at, into, deep)
		if clear.slack(p, deep) < -0.05:
			return
	st.trunks.append(Vector3(p.x, p.y, h * STEM_THICK * 1.35))
	var way := clear.turned(p, d.rotated(yaw), d, h * 0.5)
	var side := -h if mirror else h
	c.b = float(near["lift"][0])
	if near.get("limbs", false):  # round up into the crown (#1189); the tree below is still built, but thrown away: it throws the dice of all that follows
		_limbed_tree(st, clear, p, way, d.rotated(yaw + PI * 0.5), side, tile, c, mirror, near)
		st = Growth.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_uv2(Vector2(1.0, near["clear"]))
	for k in 2:
		var from: float = s[0] if k == 0 else s[3]
		var px := Rect2(tile * 96, 0, 96, 384.0 * (1.0 - from))
		_clear_card(st, clear, p, way if k == 0 else d.rotated(yaw + PI * 0.5), h * 0.5, h * (1.0 - from), px, c, mirror, rng, false, 0.0, h * from - 0.05)
	st.set_uv2(Vector2(2.0, near["clear"]))
	c.a = 0.0
	var foot := p + way * side * float(s[1])
	var top := p + way * side * float(s[2])
	var up := h * float(s[0])
	_stem(st, [Vector3(foot.x, -0.1, foot.y), Vector3(foot.x, 0.3, foot.y), Vector3(lerpf(foot.x, top.x, 0.45), up * 0.5, lerpf(foot.y, top.y, 0.45)), Vector3(top.x, up + 0.1, top.y)],
		[h * STEM_THICK * 1.35, h * STEM_THICK, h * STEM_THICK * 0.92, h * STEM_THICK * 0.86], 6, c, _bark_dice(rng))

# The same tree with trunk and boughs of round wood (wood_limbs.gd), and dice of its own.
static func _limbed_tree(st: Growth, clear: Clear, p: Vector2, way: Vector2, across: Vector2, side: float, tile: int, c: Color, mirror: bool, near: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(p)
	var h := absf(side)
	var bark := Color(c.r, c.g, c.b, 0.0)
	for k in 2:
		var at := p if k == 0 else Limbs.second(tile, p, way, across, side)
		var on := way if k == 0 else across
		var from: float = STEMS[tile][0] if k == 0 else Limbs.TREES[tile]["second"]
		var reach := clear.reach(at, on, h * 0.5)
		if reach.x + reach.y >= 0.6:  # a crown that would hang over the road is narrower on that side: cut off, it ended in a straight edge with loose bits
			st.set_uv2(Vector2(1.0, near["clear"]))
			for s: float in [-1.0, 1.0]:
				var wide := reach.x if s < 0.0 else reach.y
				_card(st, at + on * wide * 0.5 * s, on, wide * 0.5, h * (1.0 - from), Rect2(tile * 96 + (0 if (s < 0.0) != mirror else 48), 0, 48, 384.0 * (1.0 - from)), c, mirror, -1.0, null, h * from - 0.05)
		st.set_uv2(Vector2(2.0, near["clear"]))
		Limbs.grow(st, tile, at, on, side, reach * 2.0 / h, bark, k == 0, rng)

# Thin birches between the first trees, leaning towards the light of the open ground, some of them bent or snapped. Only the dice are thrown here.
static func _birches(clear: Clear, a: Vector2, b: Vector2, into: Vector2, rng: RandomNumberGenerator, near: Dictionary) -> Array:
	var out := []
	var n: Dictionary = near["birch"]
	var d := (b - a).normalized()
	var t := rng.randf() * float(n["step"])
	while t < a.distance_to(b):
		for k in rng.randi_range(1, int(n["clump"])):
			var p := clear.stand(a + d * (t + rng.randf_range(-0.8, 0.8)) + into * rng.randf() * float(n["d"]), into, float(near["stem_deep"]))
			if clear.slack(p, float(near["stem_deep"])) < -0.05:
				continue
			var h := rng.randf_range(n["h"][0], n["h"][1])
			var r := rng.randf_range(n["r"][0], n["r"][1])
			var lean := (d * rng.randf_range(-1.0, 1.0) + into * rng.randf_range(-0.1, 0.9)) * float(n["lean"]) * h
			var tip := Vector3(lean.x, 0, lean.y)
			var pts := [Vector3(0, -0.1, 0), tip * 0.12 + Vector3(0, h * 0.33, 0), tip * 0.45 + Vector3(0, h * 0.68, 0), tip + Vector3(0, h, 0)]
			var one := {"at": p, "d": d, "pts": pts, "r": r, "c": Color(rng.randf(), 0, 0.0, 1.0), "dice": _bark_dice(rng), "twigs": []}
			for i in rng.randi_range(2, 4):  # what is left of its twigs: the bare bushes of the near sheet, standing in the crown
				var u := rng.randf_range(0.45, 0.9)
				var on: Vector3 = (pts[1] as Vector3).lerp(pts[3], (u - 0.33) / 0.67)
				var half := rng.randf_range(0.5, 0.95)
				var way := d.rotated(rng.randf_range(-1.2, 1.2))
				if clear.reach(p + Vector2(on.x, on.z), way, half) == Vector2(half, half):
					one["twigs"].append([on, way, half, Rect2((0 if rng.randf() < 0.7 else 3) * 64, 384, 64, 128), Color(rng.randf() * 0.6, 0, 0.1, 0.0), rng.randf() < 0.5])
			out.append(one)
		t += float(n["step"]) * rng.randf_range(0.4, 1.7)
	return out

# They move along the edge until they stand free: a birch whose foot is inside a thick trunk comes out of its bark in mid-air (#1189).
static func _grow_birches(st: Growth, clear: Clear, all: Array, near: Dictionary) -> void:
	for n: Dictionary in all:
		var pts: Array = n["pts"]
		var bow := Vector2(pts[2].x, pts[2].z)
		var at := Vector2.INF
		for i in 61:
			var p: Vector2 = n["at"] + n["d"] * 0.1 * ((i + 1) / 2) * (1.0 if i % 2 else -1.0)
			if clear.slack(p, float(near["stem_deep"])) >= -0.05 and st.trunks.all(func(q: Vector3) -> bool:
					return Geometry2D.get_closest_point_to_segment(Vector2(q.x, q.y), p, p + bow).distance_to(Vector2(q.x, q.y)) > q.z + float(n["r"]) * 1.25 + 0.15):
				at = p
				break
		if at == Vector2.INF:
			continue
		st.plant()
		st.birches.append(at)
		var foot := Vector3(at.x, 0, at.y)
		st.set_uv2(Vector2(2.0, near["clear"]))
		var r: float = n["r"]
		_stem(st, pts.map(func(q: Vector3) -> Vector3: return q + foot), [r * 1.25, r, r * 0.7, r * 0.3], 5, n["c"], n["dice"])
		st.set_uv2(Vector2(1.0, near["clear"]))
		for w: Array in n["twigs"]:
			var on: Vector3 = w[0] + foot
			if clear.reach(Vector2(on.x, on.z), w[1], w[2]) == Vector2(w[2], w[2]):
				_card(st, Vector2(on.x, on.z), w[1], w[2], float(w[2]) * 2.0, w[3], w[4], w[5], -1.0, null, on.y - 0.3)

# Where on the bark a stem begins, round and along, and how it is turned.
static func _bark_dice(rng: RandomNumberGenerator) -> Array:
	return [rng.randf() * 4.0, rng.randf() * 8.0, rng.randf() * TAU]

# A round stem through these points, bark in metres.
static func _stem(st: Growth, pts: Array, r: Array, sides: int, c: Color, dice: Array) -> void:
	var u0: float = dice[0]
	var v0: float = dice[1]
	var turn: float = dice[2]
	for i in pts.size() - 1:
		var v := [v0 - (pts[i] as Vector3).y, v0 - (pts[i + 1] as Vector3).y]
		for k in sides:
			var q := []
			for e: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var n := Vector3.RIGHT.rotated(Vector3.UP, turn + TAU * (k + e.x) / sides)
				q.append([(pts[i + e.y] as Vector3) + n * float(r[i + e.y]), n, Vector2(u0 + (k + e.x) * TAU * float(r[1]) / sides, v[e.y])])
			for e: int in [0, 1, 2, 0, 2, 3]:
				st.set_color(c)
				st.set_normal(q[e][1])
				st.set_uv(q[e][2])
				st.put(q[e][0])

# Day or night undergrowth under the wood of this place (#996); nothing happens where the edge has no "day".
static func at_hour(place: Node, hour: float) -> void:
	var edge := place.get_node_or_null("DarkEdge")
	for n: Node in edge.get_children() if edge != null else []:
		var mi := n as MeshInstance3D
		if not mi.has_meta("day_mesh"):
			continue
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
	var st := Growth.new()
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
static func _far(st: Growth, n: Dictionary, line: Array) -> void:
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
static func _band(st: Growth, cfg: Dictionary, a: Vector2, b: Vector2, off: Vector2, n: Dictionary, rng: RandomNumberGenerator, torn: RandomNumberGenerator = null, clear: Clear = null, deep := 0.0) -> void:
	var d := (b - a).normalized()
	var share := float(n["share"])
	var t := 0.0
	while t < a.distance_to(b):
		var p := a + d * t + off
		if _in_gap(cfg, p):
			t += float(n["step"])
			continue
		st.plant(deep)
		var px := Rect2(THICKET.position + Vector2(THICKET.size.x * rng.randf() * (1.0 - share), 0.0), Vector2(THICKET.size.x * share, THICKET.size.y))
		var way := d.rotated(rng.randf_range(-0.12, 0.12))
		var half := float(n["w"]) * rng.randf_range(0.4, 0.62)
		var h := rng.randf_range(n["h"][0], n["h"][1]) * _tall(cfg, p)
		var c := Color(rng.randf() * 0.5, 0.0, 0.0, rng.randf())
		var mirror := rng.randf() < 0.5
		if clear == null:
			_card(st, p, way, half, h, px, c, mirror, -1.0, torn)
		else:
			c.r = 0.25  # one tone, or their long cut sides show by day as pale slabs
			p = clear.stand(p, off.normalized(), deep)
			_clear_card(st, clear, p, clear.turned(p, way, d, half, deep), half, h, px, c, mirror, torn, true, deep)
		t += float(n["step"])

static func _in_gap(cfg: Dictionary, p: Vector2) -> bool:
	for g: Array in cfg.get("gaps", []):
		if p.x > g[0] and p.x < g[1] and p.y > g[2] and p.y < g[3]:
			return true
	return false

static func _card(st: Growth, p: Vector2, d: Vector2, half: float, h: float, px: Rect2, c: Color, mirror: bool, top := -1.0, torn: RandomNumberGenerator = null, foot := -0.05) -> void:
	var u0 := (px.end.x if mirror else px.position.x) / 512.0
	var u1 := (px.position.x if mirror else px.end.x) / 512.0
	var a := Vector3(p.x - d.x * half, foot, p.y - d.y * half)
	var b := Vector3(p.x + d.x * half, foot, p.y + d.y * half)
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
		st.put(v[i])

# The same card with both sides cut like the outline of a spruce, boughs out and in, narrower to the top: by day a straight side shows (#996).
const BOUGHS := [0.0, 0.1, 0.17, 0.3, 0.36, 0.52, 0.58, 0.75, 0.81, 1.0]
static func _torn_card(st: Growth, a: Vector3, b: Vector3, up: Vector3, px: Rect2, u0: float, u1: float, c: Color, rng: RandomNumberGenerator) -> void:
	var rows: Array = []
	for i in BOUGHS.size():
		var y: float = BOUGHS[i]
		var cut := [0.0, 0.0]
		for s in 2:
			cut[s] = y * 0.2 + (rng.randf_range(0.0, 0.05) if i % 2 == 0 else rng.randf_range(0.08, 0.22))
		rows.append([cut[0], 1.0 - cut[1], y])
	_ragged(st, a, b, up, px, u0, u1, c, rows)

# A card that may be cut on either side where it would reach out over open ground: the cut runs in and out like boughs. all = tear also the ends that fit.
static func _clear_card(st: Growth, clear: Clear, p: Vector2, d: Vector2, half: float, h: float, px: Rect2, c: Color, mirror: bool, rng: RandomNumberGenerator, all := false, deep := 0.0, foot := -0.05) -> void:
	var r := clear.reach(p, d, half, deep)
	if r.x + r.y < 0.6:
		return
	if not all and r == Vector2(half, half):
		_card(st, p, d, half, h, px, c, mirror, -1.0, null, foot)
		return
	var rows: Array = []
	for i in BOUGHS.size():
		var y: float = BOUGHS[i]
		var cut := [0.0, 0.0]
		for s in 2:
			var tooth := (rng.randf_range(0.0, 0.05) if i % 2 == 0 else rng.randf_range(0.08, 0.22)) if all or r[s] < half else 0.0
			cut[s] = (half - r[s]) / (half * 2.0) + (r.x + r.y) / (half * 2.0) * (tooth + (y * 0.2 if all else 0.0))
		rows.append([cut[0], 1.0 - cut[1], y])
	var a := Vector3(p.x - d.x * half, foot, p.y - d.y * half)
	var b := Vector3(p.x + d.x * half, foot, p.y + d.y * half)
	_ragged(st, a, b, Vector3(0, h, 0), px, (px.end.x if mirror else px.position.x) / 512.0, (px.position.x if mirror else px.end.x) / 512.0, c, rows)

static func _ragged(st: Growth, a: Vector3, b: Vector3, up: Vector3, px: Rect2, u0: float, u1: float, c: Color, rows: Array) -> void:
	for i in rows.size() - 1:
		var lo: Array = rows[i]
		var hi: Array = rows[i + 1]
		for q: Array in [[lo[0], lo[2]], [lo[1], lo[2]], [hi[1], hi[2]], [lo[0], lo[2]], [hi[1], hi[2]], [hi[0], hi[2]]]:
			st.set_color(c)
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(lerpf(u0, u1, q[0]), (px.end.y - px.size.y * float(q[1])) / 512.0))
			st.put(a.lerp(b, q[0]) + up * float(q[1]))
