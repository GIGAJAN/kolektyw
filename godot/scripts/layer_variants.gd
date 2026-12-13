# Brick look variants A-E (#481): which wear-layer material the depot 6 brick walls use, and live switching for choosing by playing.
# The walls share ONE ShaderMaterial (Depot6Merge "layer:brick_wall"); a switch copies the texture and numbers of another baked
# variant (materials/layers/<name>.tres) into it, so nothing is rebuilt. Order and letters come from data/wear_layers.json.
class_name LayerVariants
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")

static func names() -> Array:
	return (GameData.load_data("wear_layers")["textures"] as Dictionary).keys()

static func active_name() -> String:
	var cfg := GameData.load_data("wear_layers")
	var a := String(cfg.get("active", "brick_red"))
	return a if (cfg["textures"] as Dictionary).has(a) else "brick_red"

# "B  Zróżnicowana"
static func title(name: String) -> String:
	var e := GameData.load_data("wear_layers")["textures"][name] as Dictionary
	return "%s  %s" % [e.get("letter", "?"), e.get("name", name)]

# Copy every parameter of variant `name` onto `live`.
static func apply(live: ShaderMaterial, name: String) -> bool:
	var src := load("res://materials/layers/%s.tres" % name) as ShaderMaterial
	if src == null or live.shader == null:
		return false
	for u in live.shader.get_shader_uniform_list():
		live.set_shader_parameter(u["name"], src.get_shader_parameter(u["name"]))
	live.set_meta("layer_name", name)
	return true

static func next_name(current: String) -> String:
	var all := names()
	return all[(all.find(current) + 1) % all.size()]
