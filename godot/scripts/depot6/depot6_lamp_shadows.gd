# Shadows of the depot 6 hall lamps (#637): every shadowed light redraws the hall, so only the `shadowNearest` lamps nearest
# to the camera cast shadows (interiors.json "mercury"."light"), picked again every `shadowEvery` seconds.
class_name Depot6LampShadows
extends Node

const GameData := preload("res://scripts/game_data.gd")

var _lamps: Array[SpotLight3D] = []
var _nearest := 3
var _every := 0.25
var _left := 0.0

func _ready() -> void:
	name = "LampShadows"
	var cfg: Dictionary = GameData.load_data("depot6/interiors")["mercury"]["light"]
	_nearest = int(cfg["shadowNearest"])
	_every = float(cfg["shadowEvery"])
	for n in get_parent().find_children("*", "SpotLight3D", true, false):
		if n.has_meta("mercury"):
			_lamps.append(n)

func _process(delta: float) -> void:
	_left -= delta
	if _left > 0.0:
		return
	_left = _every
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		update(cam.global_position)

# Lamps that give no light now (hall not drawn, bulb dropped out, faded out by distance) take no place in the budget.
func update(eye: Vector3) -> void:
	var lit: Array = []
	for l in _lamps:
		var d := l.global_position.distance_to(eye)
		if l.is_visible_in_tree() and l.light_energy > 0.0 and d < l.distance_fade_begin + l.distance_fade_length:
			lit.append([d, l])
	lit.sort_custom(func(a, b): return a[0] < b[0])
	var keep := lit.slice(0, _nearest).map(func(e): return e[1])
	for l in _lamps:
		l.shadow_enabled = l in keep
