# Depot 6 default is "whole object" (#634): a ShaderMaterial the map hands out must not be in its old tile mode (style 0 / proc 0).
# The shader defaults stay as they are (the old places use them); this only changes what depot 6 gets. Data that sets style / proc
# explicitly (roofs style 2, wall proc 1...) keeps its value. proc 0 -> 1 (plain base) is a stop-gap with a warning: pick the right
# proc mode (planks, plates...) in the data of that material. Shared .tres files are never changed, a copy is.
class_name Depot6WholeObject
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
static var _fixed := {}  # source material -> what depot 6 uses (itself, or one fixed copy, so surfaces still merge by material)

static func ensure(m: Material) -> Material:
	if m == null:
		return m
	if _fixed.has(m):  # material() is called for every piece of the map: decide once per material (build time, #634)
		return _fixed[m]
	_fixed[m] = _decide(m)
	return _fixed[m]

# Which switch each wear shader has. A table, not get_shader_uniform_list(): asking a shader for its uniforms parses it during the
# map build (+50 ms, over the depot6_test build limit). test/depot6_whole_object_test.gd checks the table against the real shaders.
const SWITCH := {
	"res://shaders/wall_wear.gdshader": "proc", "res://shaders/surface_wear.gdshader": "proc",
	"res://shaders/floor_wear.gdshader": "proc", "res://shaders/rolling_wear.gdshader": "proc",
	"res://shaders/ground_wear.gdshader": "style", "res://shaders/roof_wear.gdshader": "style", "res://shaders/shed_wear.gdshader": "style",
}

static func _decide(m: Material) -> Material:
	var sm := m as ShaderMaterial
	if sm == null or sm.shader == null or not SWITCH.has(sm.shader.resource_path):
		return m
	if _excepted(sm.resource_path):  # data/depot6/whole_object_exceptions.json (e.g. the calm #588 grating tile): keep as it is
		return m
	var sw: String = SWITCH[sm.shader.resource_path]
	if sw == "proc" and sm.shader.resource_path.ends_with("rolling_wear.gdshader"):
		if not bool(sm.get_shader_parameter("triplanar")):  # model in uv mode: its own one-off picture, proc does not apply
			return m
		if not bool(sm.get_shader_parameter("use_tex")):  # flat rolling colour: nothing can repeat
			return m
	var v: Variant = sm.get_shader_parameter(sw)  # null = the shader default, which is 0 for proc and style
	if v != null and float(v) >= 0.5:
		return m
	var c := sm.duplicate() as ShaderMaterial
	c.set_shader_parameter(sw, 1.0)
	if sw == "proc":
		push_warning("Depot6WholeObject: %s had proc 0 (old tile), now 1 (plain): choose a proc mode in its data" % (sm.resource_path if sm.resource_path != "" else sm.shader.resource_path))
	return c

static var _exc: Array = []

static func _excepted(path: String) -> bool:
	if path == "":
		return false
	if _exc.is_empty():
		_exc = GameData.load_data("depot6/whole_object_exceptions").get("entries", [])
	return _exc.any(func(e): return path.begins_with(String(e.get("match", "@"))))
