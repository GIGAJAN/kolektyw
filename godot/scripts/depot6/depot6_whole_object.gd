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

static func _decide(m: Material) -> Material:
	var sm := m as ShaderMaterial
	if sm == null or sm.shader == null:
		return m
	var need_style := _is_zero(sm, "style")
	if _excepted(sm.resource_path):  # data/depot6/whole_object_exceptions.json (e.g. the calm #588 grating tile): keep as it is
		return m
	var uv_mode := _has(sm, "triplanar") and not bool(sm.get_shader_parameter("triplanar"))  # one-off model picture: proc does not apply
	var flat := _has(sm, "use_tex") and not bool(sm.get_shader_parameter("use_tex"))  # flat rolling colour: nothing can repeat
	var need_proc := _is_zero(sm, "proc") and not uv_mode and not flat
	if not need_style and not need_proc:
		return m
	var c := sm.duplicate() as ShaderMaterial
	if need_style:
		c.set_shader_parameter("style", 1.0)
	if need_proc:
		c.set_shader_parameter("proc", 1.0)
		push_warning("Depot6WholeObject: %s had proc 0 (old tile), now 1 (plain): choose a proc mode in its data" % (sm.resource_path if sm.resource_path != "" else sm.shader.resource_path))
	return c

static func _has(sm: ShaderMaterial, uname: String) -> bool:
	for u in sm.shader.get_shader_uniform_list():
		if String(u["name"]) == uname:
			return true
	return false

static func _is_zero(sm: ShaderMaterial, uname: String) -> bool:
	for u in sm.shader.get_shader_uniform_list():
		if String(u["name"]) == uname:
			var v: Variant = sm.get_shader_parameter(uname)
			if v == null:
				v = RenderingServer.shader_get_parameter_default(sm.shader.get_rid(), uname)
			return v == null or float(v) < 0.5
	return false

static var _exc: Array = []

static func _excepted(path: String) -> bool:
	if path == "":
		return false
	if _exc.is_empty():
		_exc = GameData.load_data("depot6/whole_object_exceptions").get("entries", [])
	return _exc.any(func(e): return path.begins_with(String(e.get("match", "@"))))
