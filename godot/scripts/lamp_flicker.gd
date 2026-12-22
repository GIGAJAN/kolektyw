# A bad contact in one bulb (#659): steady light most of the time, now and then a few short drop-outs, rarely a longer one.
# The timing comes from the light's "flicker" block (cellar: data/cellar/layout.json); tools/bake_place.gd puts this script on the light.
# Never a strobe: "gap" keeps the light on for at least that long between two drop-outs.
extends OmniLight3D

@export var timing: Dictionary = {}
@export var bulb_path: NodePath  # the glass of the same lamp, goes dark together with the light

signal switched(on: bool)  # the bad contact opened or closed (cellar_sounds.gd buzzes on it)

const Pal := preload("res://scripts/palette.gd")

var _full := 0.0
var _left := 0.0
var _drops := 0  # drop-outs still to come in this burst
var _on := true
var _dead_glass: StandardMaterial3D
var _lit_glass: Material
var _glass: MeshInstance3D
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_full = light_energy
	_dead_glass = StandardMaterial3D.new()
	_dead_glass.albedo_color = Pal.GLASS_DIRTY
	_glass = get_node_or_null(bulb_path) as MeshInstance3D
	if _glass != null:
		_lit_glass = _glass.material_override
	_rng.seed = int(timing.get("seed", 1))
	_left = _range("steady")

func _range(key: String) -> float:
	var r: Array = timing[key]
	return _rng.randf_range(float(r[0]), float(r[1]))

func _process(delta: float) -> void:
	_left -= delta
	if _left > 0.0:
		return
	if _on:
		if _drops <= 0:
			_drops = roundi(_range("drops"))
		_drops -= 1
		_set_on(false)
		_left = _range("longOut" if _rng.randf() < float(timing["longChance"]) else "out")
	else:
		_set_on(true)
		_left = _range("gap" if _drops > 0 else "steady")

func is_on() -> bool:
	return _on

func _set_on(v: bool) -> void:
	if v != _on:
		_on = v
		switched.emit(v)
	light_energy = _full if v else 0.0
	if _glass != null:
		_glass.material_override = _lit_glass if v else _dead_glass
