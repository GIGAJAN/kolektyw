# What the camera does to "sell the body" (#1074), a helper of player.gd: a slight roll into a strafe and a small nod forward
# when you stop from a run. Every number is zero in the "classic" profile. Only the view moves: nothing here changes where the
# body goes or how loud it is. (The head bob, one dip per footstep, is player.gd's own, the same in both profiles: #1076.)
extends RefCounted

const ROLL_EASE := 10.0

var roll := 0.0              # radians for the head (z axis); strafing right = negative, like leaning right
var nod := 0.0               # metres down and forward

var _roll_deg: float
var _stop_dip: float
var _stop_time: float
var _walk_speed: float
var _stop_t := -1.0

func _init(cfg: Dictionary) -> void:
	_roll_deg = float(cfg["strafeRollDeg"])
	_stop_dip = float(cfg["stopDip"])
	_stop_time = float(cfg["stopDipTime"])
	_walk_speed = float(cfg["walkSpeed"])

func stopped_running() -> void:
	_stop_t = 0.0

# `side`: your own sideways speed (m/s, + = right), 0 off the ground. `scale`: the head bob comfort setting.
func update(delta: float, side: float, scale: float) -> void:
	var want := -deg_to_rad(_roll_deg) * clampf(side / _walk_speed, -1.0, 1.0) * scale
	roll = lerpf(roll, want, 1.0 - exp(-ROLL_EASE * delta))
	nod = 0.0
	if _stop_t >= 0.0 and _stop_dip > 0.0:
		_stop_t += delta
		if _stop_t >= _stop_time:
			_stop_t = -1.0
		else:
			nod = _stop_dip * sin(PI * _stop_t / _stop_time) * scale
