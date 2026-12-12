# Slide: C (or Ctrl) while sprinting. A fixed direction, fast at first, easing out to crouch-walk speed.
# Our JS game's rule (src/raid/playerControls.js, slide). player.gd does the crouching, the stamina and the camera.
extends RefCounted

var active := false
var by_ctrl := false     # started with Ctrl (hold): you stand up again afterwards if Ctrl is let go
var dir := Vector3.ZERO  # horizontal, unit length
var t := 0.0

var _time: float
var _speed: float
var _crouch_speed: float
var _eye: float
var _stamina: float
var _tilt: float

func _init(cfg: Dictionary) -> void:
	_time = float(cfg["slideTime"])
	_speed = float(cfg["slideSpeed"])
	_crouch_speed = float(cfg["crouchSpeed"])
	_eye = float(cfg["slideEyeHeight"])
	_stamina = float(cfg["slideStamina"])
	_tilt = float(cfg["slideTilt"])

func stamina_cost() -> float:
	return _stamina

func eye_height() -> float:
	return _eye

func tilt() -> float:
	return _tilt

func start(horizontal_velocity: Vector3, ctrl: bool) -> void:
	horizontal_velocity.y = 0.0
	dir = horizontal_velocity.normalized()
	by_ctrl = ctrl
	t = 0.0
	active = true

func stop() -> void:
	active = false

# Advance the clock; returns the horizontal speed for this tick (ends itself when the time is up).
func tick(delta: float) -> float:
	t += delta
	if t >= _time:
		active = false
	var k := clampf(t / _time, 0.0, 1.0)
	return lerpf(_speed, _crouch_speed, 1.0 - (1.0 - k) * (1.0 - k))
