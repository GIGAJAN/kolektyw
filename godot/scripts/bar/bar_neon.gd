# The tired life of the bar's neon sign (#1123): one letter sags, goes out and comes back, the whole sign breathes a little, and its one weak red light
# (no shadow) follows. Always eased and never quicker than a few changes in a second: no strobing. Seeded; numbers: data/bar/sample.json "neon".
# (Depot6LampFlicker snaps a lamp of its own on and off in fast bursts, the opposite of what is wanted here.)
extends Node3D

const Pal := preload("res://scripts/palette.gd")

var light: OmniLight3D
var tired := 1.0  # how bright the tired letter is now, 0..1

var _t: Dictionary
var _full := 0.0
var _mat: StandardMaterial3D
var _goal := 1.0
var _left := 0.0
var _time := 0.0
var _rng := RandomNumberGenerator.new()

func setup(cfg: Dictionary, letter: MeshInstance3D) -> void:
	_t = cfg["flicker"]
	_rng.seed = int(_t["seed"])
	_mat = letter.material_override.duplicate() as StandardMaterial3D
	letter.material_override = _mat
	var l: Dictionary = cfg["light"]
	light = OmniLight3D.new()
	light.name = "Light"
	light.position = Vector3(l["at"][0], l["at"][1], l["at"][2])
	light.light_color = (Pal.new().get_script() as GDScript).get_script_constant_map()[String(l["color"])] as Color
	light.omni_range = float(l["range"])
	light.omni_attenuation = float(l["attenuation"])
	light.light_specular = 0.0
	light.shadow_enabled = false
	_full = float(l["energy"])
	add_child(light)
	_left = _range("steady")
	_show()

func _range(key: String) -> float:
	return _rng.randf_range(float(_t[key][0]), float(_t[key][1]))

func _process(delta: float) -> void:
	_time += delta
	_left -= delta
	if _left <= 0.0:
		if _goal < 1.0:
			_goal = 1.0
			_left = _range("steady") if _rng.randf() > float(_t["again"]) else _range("sag")
		elif _rng.randf() < float(_t["out_share"]):
			_goal = 0.0
			_left = _range("out")
		else:
			_goal = _range("low")
			_left = _range("sag")
	tired = move_toward(tired, _goal, delta * float(_t["ease"]))
	_show()

func _show() -> void:
	var breath := 1.0 - float(_t["breath"]) * (0.5 + 0.5 * sin(_time * 1.7) * sin(_time * 0.61 + 1.0))
	_mat.albedo_color = Color.WHITE.darkened((1.0 - tired) * 0.85)
	light.light_energy = _full * breath * (0.86 + 0.14 * tired)
