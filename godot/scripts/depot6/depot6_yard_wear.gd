# Depot 6: materials of the surfaces round the paved warehouse yard ("yard:<name>" in Depot6Merge.material), worn by world position for
# that one object: each knows where its own edges, doors and drums are. Numbers: data/depot6/yard_wear.json.
class_name Depot6YardWear
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const SHADERS := {"ramp": "res://shaders/ramp_wear.gdshader", "boards": "res://shaders/hut_boards.gdshader"}
const TEXTURES := {"ramp": "res://textures/photo/panel_cc0.png", "boards": "res://materials/js/tex/js_wood.png"}
const COLORS := {"ramp": {"c_light": "CONCRETE", "c_dark": "CONCRETE_DARK", "c_dirt": "DIRT", "c_mud": "MUD", "c_moss": "MOSS", "c_rust": "RUST", "c_rust_bright": "RUST_BRIGHT"},
	"boards": {"c_wood": "WOOD", "c_wood_dark": "WOOD_DARK", "c_paint": "OXIDE_RED", "c_dirt": "DIRT", "c_mud": "MUD", "c_soot": "SOOT", "c_ash": "CONCRETE"}}
const MAX_SPOTS := 8  # size of the shader's drum array

static func material(name: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(SHADERS[name]) as Shader
	m.set_shader_parameter("photo", load(TEXTURES[name]))
	var pal: Dictionary = (Palette.new().get_script() as GDScript).get_script_constant_map()
	for k in COLORS[name]:
		m.set_shader_parameter(k, pal[COLORS[name][k]])
	var d: Dictionary = GameData.load_data("depot6/yard_wear")[name]
	for k in d:
		if String(k).begins_with("_") or k == "drums":
			continue
		var v: Variant = d[k]
		if v is Array:
			match (v as Array).size():
				2: v = Vector2(v[0], v[1])
				3: v = Vector3(v[0], v[1], v[2])
				4: v = Vector4(v[0], v[1], v[2], v[3])
		m.set_shader_parameter(k, v)
	if d.has("drums"):
		var spots := PackedVector3Array()
		for o in d["drums"]:
			spots.append(Vector3(o[0], o[1], o[2]))
		m.set_shader_parameter("drum_count", mini(spots.size(), MAX_SPOTS))
		spots.resize(MAX_SPOTS)
		m.set_shader_parameter("drums", spots)
	return m
