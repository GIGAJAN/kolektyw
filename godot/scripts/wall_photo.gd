# The photo brick wall recipe (#660, every outer red brick wall of depot 6 since #691). The same pictures and numbers for every wall;
# a wall only tells the shader how high it is and where its openings are. Walls with the same answers share one material.
# Pictures: tools/bake_photo_wall.py, shader: shaders/wall_photo.gdshader, numbers and exceptions: data/wall_photo.json.
class_name WallPhoto
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const SHADER := preload("res://shaders/wall_photo.gdshader")
const TEX := "res://textures/photo/"
const STATES := ["clean", "soot1", "soot2", "soot3", "damp1", "damp2", "wash1", "wash2"]  # the shader's order
const PREFIX := "wallphoto:"
const MAX_HOLES := 16
const INSIDE := "js:js_brick_red"  # the hall side of the same wall keeps the old brick
const SKIN := 0.02  # thickness of that inner side; its ends stay this far from the wall's ends, or they would show in the outer face of the next wall
const NO_LINTEL := 1000.0  # top of an arched window: no upright bricks over it, the arch has its own band

static var walls: Array = []  # the built brick walls: {id, side ("" = no outside), c, face (c of its outer face), a0, a1, from, h, mat}; rebuilt with the map (reset())
static var _materials := {}

static func reset() -> void:
	walls = []

# Where an E or S wall starts counting its bricks (x + z of a corner): the end of the whole straight row it stands in, so halls side by
# side share one pattern and it runs on round the corner to the N or W wall. segs = all wall segments (Depot6Walls.layout).
static func _turn(w: Dictionary, segs: Array) -> float:
	var at_end: bool = w["side"] == "E"
	var e: float = w["a1"] if at_end else w["a0"]
	var moved := true
	while moved:
		moved = false
		for s: Dictionary in segs:
			if s["kind"] == "outer" and s["side"] == w["side"] and s["color"] == "brick" and absf(float(s["c"]) - float(w["c"])) < 0.01:
				var near: float = s["a0"] if at_end else s["a1"]
				var far: float = s["a1"] if at_end else s["a0"]
				if absf(near - e) < 0.05 and absf(far - e) > 0.05:
					e = far
					moved = true
	return e + float(w["c"])

# Colour key of a brick wall segment for Depot6Zone.wall(), or "" when it keeps the old brick. The wall gets photo bricks where it
# looks outside: all of an outer wall, and of a wall between two houses the part over the lower roof.
# ops = its doors and see-through windows, wins = its other windows (Depot6Walls.emit_walls).
static func key_for(s: Dictionary, ops: Array, wins: Array, cfg: Dictionary, segs: Array) -> String:
	if s["color"] != "brick":
		return ""
	var data := GameData.load_data("wall_photo")
	var w := {"id": s["owner"]["id"], "side": "", "c": s["c"], "face": s["c"], "a0": s["a0"], "a1": s["a1"], "from": s["base"], "h": s["h"], "mat": ""}
	if s["kind"] == "outer":
		w["side"] = s["side"]
	else:  # built from the W or S house, whose E or N side it is
		var r: Dictionary = s["r"]
		var o: Dictionary = s["other"]
		w["from"] = minf(r["h"], o["h"])
		if float(s["h"]) > float(w["from"]) + 0.05:
			var up: bool = r["h"] > o["h"]
			w["id"] = r["id"] if up else o["id"]
			w["side"] = ("E" if up else "W") if s["axis"] == "z" else ("N" if up else "S")
			w["face"] = float(s["c"]) + float(s["T"]) * (0.5 if up else -0.5)
	if (data["skip"] as Array).has([w["id"], w["side"]]):
		return ""
	if w["side"] != "":
		var holes: Array[Vector4] = []
		for o in ops:
			holes.append(Vector4(o["a"], o["b"], s["base"] + float(o.get("bottom", 0.0)), s["base"] + float(o["top"])))
		for v in wins:
			holes.append(Vector4(v["a0"], v["a1"], v["y0"], v["y1"]))
		var gable := Vector3.ZERO
		if w["id"] == "odlewnia":  # the foundry draws its own windows and gables (Depot6Foundry)
			var f: Dictionary = cfg["foundry"]
			for v: Array in f["windows"]:
				if v[0] == w["side"] and absf(float(v[1]) - float(w["c"])) < 0.5 and float(v[2]) > w["a0"] and float(v[2]) < w["a1"]:
					holes.append(Vector4(float(v[2]) - float(v[3]) * 0.5, float(v[2]) + float(v[3]) * 0.5, v[4], NO_LINTEL if int(v[6]) == 1 else float(v[5])))
			var hall: Dictionary = f["hall"]
			if s["axis"] == "x" and s["kind"] == "outer" and float(w["a0"]) < float(hall["ridgeX"]) and float(w["a1"]) > float(hall["ridgeX"]):
				gable = Vector3(hall["ridgeX"], float(hall["eave"]) + float(hall["rise"]), float(hall["rise"]) / (float(hall["x1"]) - float(hall["ridgeX"])))
		if holes.size() > MAX_HOLES:
			push_warning("wall photo: %s has %d openings, the shader takes %d" % [w["id"], holes.size(), MAX_HOLES])
			holes.resize(MAX_HOLES)
		w["mat"] = _make({
			"turn_m": _turn(w, segs) if w["side"] in ["E", "S"] else -1000.0, "along_z": s["axis"] == "z", "wall": Vector4(0.0, 0.0, w["from"], maxf(s["h"], gable.y)), "holes": holes, "gable": gable,
			"lintel_h": float(cfg["facade"]["lintelH"]), "lintel_extra": float(cfg["facade"]["lintelExtra"])})
	walls.append(w)
	return "%s%d" % [PREFIX, walls.size() - 1]

# The colour key of the photo bricks of a wall (for its pilasters, lintels, cornice), "" for an inside wall.
static func skin_of(key: String) -> String:
	return walls[int(key.trim_prefix(PREFIX))]["mat"]

# The photo bricks of the wall that stands at c (0.5 m) on this side of a house, `along` metres along it, or `other`.
static func skin_at(id: String, side: String, c: float, along: float, other: String) -> String:
	for w: Dictionary in walls:
		if w["id"] == id and w["side"] == side and absf(float(w["c"]) - c) < 0.5 and along > float(w["a0"]) - 0.01 and along < float(w["a1"]) + 0.01:
			return w["mat"]
	return other

# Photo bricks round a body (chimney, water tower) from the ground to h: soot from the top, damp at the foot, no openings.
static func round_skin(x: float, z: float, r: float, h: float) -> String:
	return _make({"wall": Vector4(0.0, 0.0, 0.0, h), "round_at": Vector3(x, z, r)})

# Old models (signal box, #554): photo bricks for the outer faces, no openings known.
static func plain_skin(h: float) -> String:
	return _make({"wall": Vector4(0.0, 0.0, 0.0, h)})

# One material per different set of numbers; the recipe is the same for all.
static func _make(own: Dictionary) -> String:
	var key := "%sm%d" % [PREFIX, hash(own)]
	if _materials.has(key):
		return key
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("bricks", STATES.map(func(n: String) -> Texture2D: return load(TEX + "wall_brick_%s.png" % n)))
	m.set_shader_parameter("masks", load(TEX + "wall_masks.png"))
	var recipe: Dictionary = GameData.load_data("wall_photo")["recipe"]
	for k: String in recipe:
		m.set_shader_parameter(k, float(recipe[k]))
	for k: String in own:
		if k != "holes":
			m.set_shader_parameter(k, own[k])
	var holes: Array = (own.get("holes", []) as Array).duplicate()
	m.set_shader_parameter("hole_count", holes.size())
	while holes.size() < MAX_HOLES:
		holes.append(Vector4.ZERO)
	m.set_shader_parameter("holes", holes)
	_materials[key] = m
	return key

static func material(key: String) -> ShaderMaterial:
	return _materials[key]

# The visual boxes of one wall piece: photo brick outside and on the edges of openings, the old brick on the hall side.
static func piece(mg: Depot6Merge, key: String, axis: String, a: float, b: float, c0: float, c1: float, y0: float, y1: float) -> void:
	var w: Dictionary = walls[int(key.trim_prefix(PREFIX))]
	var ia := maxf(a, float(w["a0"]) + SKIN)
	var ib := minf(b, float(w["a1"]) - SKIN)
	var from: float = minf(y1, w["from"]) if w["side"] != "" else y1
	if from > y0 + 0.005:
		_box(mg, axis, ia, ib, c0, c1, y0, from, INSIDE)
		y0 = from
	if y1 < y0 + 0.005:
		return
	var low: bool = w["side"] in ["W", "S"]  # the outside is the c0 face
	var cut := c1 - SKIN if low else c0 + SKIN
	_photo(mg, axis, a, b, ia, ib, c0 if low else c1, cut, y0, y1, w["mat"])
	_box(mg, axis, ia, ib, cut if low else c0, c1 if low else cut, y0, y1, INSIDE)

# Outer face, top, bottom and the two ends. At the ends of the wall the end faces stand back (ia, ib): in the plane of the next wall's
# face they would flicker through it.
static func _photo(mg: Depot6Merge, axis: String, a: float, b: float, ia: float, ib: float, face: float, back: float, y0: float, y1: float, col: String) -> void:
	var at := func(u: float, c: float, y: float) -> Vector3: return Vector3(c, y, u) if axis == "z" else Vector3(u, y, c)
	var along: Vector3 = at.call(1.0, 0.0, 0.0)
	mg.quad(at.call(a, face, y0), at.call(b, face, y0), at.call(b, face, y1), at.call(a, face, y1), at.call(0.0, signf(face - back), 0.0), col)
	mg.quad(at.call(ia, face, y0), at.call(ia, back, y0), at.call(ia, back, y1), at.call(ia, face, y1), -along, col)
	mg.quad(at.call(ib, face, y0), at.call(ib, back, y0), at.call(ib, back, y1), at.call(ib, face, y1), along, col)
	mg.quad(at.call(a, face, y1), at.call(b, face, y1), at.call(b, back, y1), at.call(a, back, y1), Vector3.UP, col)
	if y0 > 0.001:
		mg.quad(at.call(a, face, y0), at.call(b, face, y0), at.call(b, back, y0), at.call(a, back, y0), Vector3.DOWN, col)

static func _box(mg: Depot6Merge, axis: String, a: float, b: float, c0: float, c1: float, y0: float, y1: float, col: String) -> void:
	if b - a < 0.005:
		return
	if axis == "z":
		mg.box(c0, c1, y0, y1, a, b, col)
	else:
		mg.box(a, b, y0, y1, c0, c1, col)
