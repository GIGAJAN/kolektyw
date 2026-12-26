# A mercury lamp bulb on its own mesh and material (#466) so it can stutter: steady glow, then a burst of snapping on and off,
# sometimes going dark for a few seconds. A sodium lamp may also sleep dead until the depot wakes (#1131, group "waking_lamps"). Timing from interiors.json "mercury"."flicker" (like LAMP_TUNING in the JS depot).
class_name Depot6LampFlicker
extends MeshInstance3D

const Pal := preload("res://scripts/palette.gd")

var _t := {}
var _mat: StandardMaterial3D
var _lit: Color
var _left := 1.0
const WAKING := "waking_lamps"
const STRIKE_K := 0.001  # glow of a lamp that only just strikes: dull pink, a hint of light

var _state := "steady"  # steady | burst | out | warm (warm only when opts "warmupFor" is set) | asleep, strike (only with opts "wake")
var _wakes_at := 0  # 0 = an ordinary lamp
var _dead_mat: Material  # the glass of a dead lamp, the same steel as the merged dead ones
var _warm := Color.BLACK
var _warm_for := 0.0
var _on := true
var _light: SpotLight3D  # optional (#478): the real light under the glass follows it
var _light_full := 0.0
var _light_col := Color.WHITE
var _snap := 0.0
var _rng := RandomNumberGenerator.new()

# opts (optional, #478): "lit" Color of the lit glass, "warm" Color to start from, "warmupFor" s: after a drop-out the lamp warms up slowly
# from "warm" to "lit" instead of snapping back (sodium lamps). "wake" level (#1131): dead until wake() gets that alertness level. Without opts it is the mercury lamp of #466, unchanged.
func setup(size: Vector3, timing: Dictionary, seed_v: float, opts := {}) -> void:
	_t = timing
	var bm := BoxMesh.new()
	bm.size = size
	mesh = bm
	_mat = StandardMaterial3D.new()
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_lit = (Pal.MERCURY_LAMP as Color).darkened(0.35)  # same as Depot6Merge's "@glow"
	if opts.has("lit"):
		_lit = opts["lit"]
	_warm = opts.get("warm", _lit)
	_warm_for = float(opts.get("warmupFor", 0.0))
	_mat.albedo_color = _lit
	if opts.has("light"):
		_light = Depot6CobraLamps.make_light(opts["light"])
		_light_full = _light.light_energy
		_light_col = _light.light_color
		_light.position = Vector3(0, -0.03, 0)
		add_child(_light)
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rng.seed = int(seed_v * 100000.0) + 7
	_left = _range("steady") * _rng.randf()
	_wakes_at = int(opts.get("wake", 0))
	if _wakes_at > 0:
		add_to_group(WAKING)
		_dead_mat = Depot6Merge.material("STEEL_DARK")
		_state = "asleep"
		_set_on(false)
		set_process(false)

# The depot's alertness is now `level` (1..3). A lamp of that level or lower strikes: stutters in dull pink, then warms up slowly.
# instant = lit at once (somebody joins a raid that is already awake). It never goes out again; calls after the first do nothing.
func wake(level: int, instant: bool) -> void:
	if _state != "asleep" or level < _wakes_at:
		return
	if _light != null:
		_light.set_meta("cobra", true)  # from now on one of the working wall lamps
	set_process(true)
	if instant:
		_state = "steady"
		_set_on(true)
		_left = _range("steady")
	else:
		_state = "strike"
		_on = false
		_snap = 0.0
		_left = _range("strikeFor")

func is_asleep() -> bool:
	return _state == "asleep"

func _range(key: String) -> float:
	var r: Array = _t[key]
	return _rng.randf_range(float(r[0]), float(r[1]))

func _set_on(v: bool) -> void:
	_on = v
	_mat.albedo_color = _lit if v else Pal.STEEL_DARK
	if _dead_mat != null:
		material_override = _mat if v else _dead_mat
	_sync_light(1.0 if v else 0.0)

# The light follows the glass: off when it is off, during the warm-up from dull pink at low energy up to full (k = 0..1).
func _sync_light(k: float) -> void:
	if _light == null:
		return
	_light.visible = k > 0.0
	var cold := _state == "warm" or _state == "strike"
	_light.light_energy = _light_full * (0.15 + 0.85 * k if cold and k > 0.0 else k)
	_light.light_color = (_warm if _warm_for > 0.0 else _light_col).lerp(_light_col, k) if cold else _light_col

func _glow_pink() -> void:
	_mat.albedo_color = _warm
	_sync_light(STRIKE_K)

func light() -> SpotLight3D:
	return _light

func color() -> Color:
	return _mat.albedo_color

# For tests: drop out now for t seconds.
func force_out(t: float) -> void:
	_state = "out"
	_set_on(false)
	_left = t

func _process(delta: float) -> void:
	_left -= delta
	if _state == "burst":
		_snap -= delta
		if _snap <= 0.0:
			_set_on(not _on)
			_snap = _rng.randf_range(0.03, 0.16)
	if _state == "strike":  # a cold lamp trying to start: weak pink blinks, longer dark between them
		_snap -= delta
		if _snap <= 0.0:
			_set_on(not _on)
			_snap = _rng.randf_range(0.04, 0.14) if _on else _rng.randf_range(0.08, 0.4)
			if _on:
				_glow_pink()
	if _state == "warm":  # slow warm-up: from dull pink to full orange
		var k := pow(clampf(1.0 - _left / _warm_for, 0.0, 1.0), 2.0)
		_mat.albedo_color = _warm.lerp(_lit, k)
		_sync_light(maxf(k, 0.001))
	if _left > 0.0:
		return
	if _state in ["out", "strike"] and _warm_for > 0.0:
		_set_on(true)
		_state = "warm"
		_left = _warm_for
		_glow_pink()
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
