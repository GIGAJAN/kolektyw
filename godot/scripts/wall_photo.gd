# The photo brick wall recipe (#660): which depot 6 walls use it and one material per wall. The same pictures and numbers for every
# wall; a wall only tells the shader where it starts and ends, how high it is and where its openings are.
# Pictures: tools/bake_photo_wall.py, shader: shaders/wall_photo.gdshader, numbers and the list of walls: data/wall_photo.json.
class_name WallPhoto
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const SHADER := preload("res://shaders/wall_photo.gdshader")
const TEX := "res://textures/photo/"
const STATES := ["clean", "soot1", "soot2", "soot3", "damp1", "damp2", "wash1", "wash2"]  # the shader's order
const PREFIX := "wallphoto:"
const MAX_HOLES := 16
const INSIDE := "js:js_brick_red"  # the hall side of the same wall keeps the old brick
const SKIN := 0.02  # thickness of that inner side

static var _materials := {}

# Colour key ("wallphoto:<id>:<side>") of an outer brick wall segment of depot 6, or "" when it does not use the recipe.
# ops = its doors and see-through windows, wins = its steel windows (Depot6Walls.emit_walls).
static func key_for(s: Dictionary, ops: Array, wins: Array, facade: Dictionary) -> String:
	if s["kind"] != "outer" or s["color"] != "brick":
		return ""
	var cfg := GameData.load_data("wall_photo")
	if not (cfg["walls"] as Array).has([s["r"]["id"], s["side"]]):
		return ""
	var holes: Array[Vector4] = []
	for o in ops:
		holes.append(Vector4(o["a"], o["b"], s["base"] + float(o.get("bottom", 0.0)), s["base"] + float(o["top"])))
	for w in wins:
		holes.append(Vector4(w["a0"], w["a1"], w["y0"], w["y1"]))
	if holes.size() > MAX_HOLES:
		push_warning("wall photo: %s has %d openings, the shader takes %d" % [s["r"]["id"], holes.size(), MAX_HOLES])
	var key := "%s%s:%s" % [PREFIX, s["r"]["id"], s["side"]]
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("bricks", STATES.map(func(n: String) -> Texture2D: return load(TEX + "wall_brick_%s.png" % n)))
	m.set_shader_parameter("masks", load(TEX + "wall_masks.png"))
	for k: String in cfg["recipe"]:
		m.set_shader_parameter(k, float(cfg["recipe"][k]))
	m.set_shader_parameter("along_z", s["axis"] == "z")
	m.set_shader_parameter("wall", Vector4(s["a0"], s["a1"], s["base"], s["h"]))
	m.set_shader_parameter("seed", float(hash(key) % 1000) / 1000.0)
	m.set_shader_parameter("hole_count", mini(holes.size(), MAX_HOLES))
	holes.resize(MAX_HOLES)
	m.set_shader_parameter("holes", holes)
	m.set_shader_parameter("lintel_h", float(facade["lintelH"]))
	m.set_shader_parameter("lintel_extra", float(facade["lintelExtra"]))
	_materials[key] = m
	return key

static func material(key: String) -> ShaderMaterial:
	return _materials[key]

# The visual boxes of one wall piece: photo brick outside and on the edges of openings, the old brick on the hall side.
static func piece(mg: Depot6Merge, key: String, axis: String, a: float, b: float, c0: float, c1: float, y0: float, y1: float) -> void:
	var low := key.ends_with(":W") or key.ends_with(":S")  # the outside is the c0 face
	var cut := c1 - SKIN if low else c0 + SKIN
	for part in [[c0, cut, key if low else INSIDE], [cut, c1, INSIDE if low else key]]:
		if axis == "z":
			mg.box(part[0], part[1], y0, y1, a, b, part[2])
		else:
			mg.box(a, b, y0, y1, part[0], part[1], part[2])
