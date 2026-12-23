# A sodium lamp that is dying (#861): dark for seconds, then it stutters, catches for a moment and goes out again. Put under a lamp made by LampPost.
# cfg (seconds): off [from, to], on [from, to], spits [from, to] = how often it stutters before it catches, spit [from, to] = length of one; seed.
extends Node

const Pal := preload("res://scripts/palette.gd")

var _cfg: Dictionary
var _rng := RandomNumberGenerator.new()
var _light: Light3D
var _glass: MeshInstance3D
var _hot: Material
var _cold: StandardMaterial3D
var _left := 0.0   # seconds until the next change
var _spits := 0    # changes still to come before it catches
var lit := true

static func add_to(lamp: Node3D, cfg: Dictionary) -> void:
	var n: Node = new()
	n.name = "Flicker"
	n.set("_cfg", cfg)
	lamp.add_child(n)

func _ready() -> void:
	_rng.seed = int(_cfg["seed"])
	_light = get_parent().get_node("Light")
	_glass = get_parent().get_node("Glass")
	_hot = _glass.material_override
	_cold = (_hot as StandardMaterial3D).duplicate() as StandardMaterial3D
	_cold.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	_cold.albedo_color = Pal.CAB_GLASS
	_set_lit(false)
	_left = _between("off")

func _process(delta: float) -> void:
	_left -= delta
	if _left > 0.0:
		return
	if _spits > 0:
		_spits -= 1
		_set_lit(not lit)
		_left = _between("spit") if _spits > 0 else _between("on") if lit else _between("off")
	elif lit:
		_set_lit(false)
		_left = _between("off")
	else:
		_spits = _rng.randi_range(int(_cfg["spits"][0]), int(_cfg["spits"][1])) * 2 + 1  # odd: it ends lit

func _set_lit(on: bool) -> void:
	lit = on
	_light.visible = on
	_glass.material_override = _hot if on else _cold

func _between(key: String) -> float:
	return _rng.randf_range(_cfg[key][0], _cfg[key][1])
