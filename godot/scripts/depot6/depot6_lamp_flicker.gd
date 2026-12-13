# A mercury lamp bulb on its own mesh and material (#466) so it can stutter: steady glow, then a burst of snapping on and off,
# sometimes going dark for a few seconds. Timing from interiors.json "mercury"."flicker" (like LAMP_TUNING in the JS depot).
class_name Depot6LampFlicker
extends MeshInstance3D

const Pal := preload("res://scripts/palette.gd")

var _t := {}
var _mat: StandardMaterial3D
var _lit: Color
var _left := 1.0
var _state := "steady"  # steady | burst | out
var _on := true
var _snap := 0.0
var _rng := RandomNumberGenerator.new()

func setup(size: Vector3, timing: Dictionary, seed_v: float) -> void:
	_t = timing
	var bm := BoxMesh.new()
	bm.size = size
	mesh = bm
	_mat = StandardMaterial3D.new()
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_lit = (Pal.MERCURY_LAMP as Color).darkened(0.35)  # same as Depot6Merge's "@glow"
	_mat.albedo_color = _lit
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rng.seed = int(seed_v * 100000.0) + 7
	_left = _range("steady") * _rng.randf()

func _range(key: String) -> float:
	var r: Array = _t[key]
	return _rng.randf_range(float(r[0]), float(r[1]))

func _set_on(v: bool) -> void:
	_on = v
	_mat.albedo_color = _lit if v else Pal.STEEL_DARK

func _process(delta: float) -> void:
	_left -= delta
	if _state == "burst":
		_snap -= delta
		if _snap <= 0.0:
			_set_on(not _on)
			_snap = _rng.randf_range(0.03, 0.16)
	if _left > 0.0:
		return
	match _state:
		"steady":
			if _rng.randf() < float(_t["dropShare"]):
				_state = "out"
				_set_on(false)
				_left = _range("off")
			else:
				_state = "burst"
				_snap = 0.0
				_left = _range("burstFor")
		_:
			_state = "steady"
			_set_on(true)
			_left = _range("steady")
