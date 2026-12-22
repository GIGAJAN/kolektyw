# Limping on hurt legs (#763, a helper of player.gd): the uneven gait (a long step onto the bad leg, a short one off it) and the
# view that sinks and tips while your weight is on that leg. Numbers: data/health.json LIMP. Sounds: limp_sound.gd.
# Test: test/limp_test.gd.
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const MAX_ROLL_DEG := 2.0   # a harder limit than the data: more tip than this makes people sick
const EASE := 20.0          # per second: no jump of the view when you stop, land or heal mid-step

var cam_y := 0.0            # metres, added to the eye height
var cam_roll := 0.0         # radians, added to the head's tilt
var bad_next := true        # the next footfall is the bad leg's
var _y := 0.0               # the limp's own part of cam_y / cam_roll
var _roll := 0.0
var _sway := 0.0            # vodka's slow sway (#786): its amplitude now, degrees, and its place in the swing
var _sway_t := 0.0

func _cfg() -> Dictionary:
	return GameData.load_data("health")["LIMP"] as Dictionary

# Metres to the next footfall, from the normal stride of this gait.
func stride(base: float, level: int) -> float:
	if level == 0:
		return base
	var u := float(_cfg()["unevenStride"])
	return base * (1.0 + u if bad_next else 1.0 - u)

# A foot came down: true if it was the bad leg's.
func footfall(level: int) -> bool:
	if level == 0:
		bad_next = true
		return false
	var bad := bad_next
	bad_next = not bad_next
	return bad

# Every physics tick. `progress` 0..1 = how far into the current step; `scale` = the head bob comfort setting.
func update(delta: float, level: int, walking: bool, progress: float, scale: float, tilt_on: bool, sway_deg := 0.0, sway_dip := 0.0) -> void:
	var cfg := _cfg()
	if not bool(cfg["camera"]):
		cam_y = 0.0
		cam_roll = 0.0
		_y = 0.0
		_roll = 0.0
		_sway = 0.0
		return
	var w := 0.0
	if level > 0 and walking and not bad_next:   # standing on the bad leg
		w = pow(sin(PI * clampf(progress, 0.0, 1.0)), 2.0) * scale
	var side := 1.0 if String(cfg["side"]) == "left" else -1.0
	var roll := deg_to_rad(minf(float((cfg["rollDeg"] as Array)[level]), MAX_ROLL_DEG)) if tilt_on else 0.0
	var k := 1.0 - exp(-EASE * delta)
	_y = lerpf(_y, -float((cfg["dipM"] as Array)[level]) * w, k)
	_roll = lerpf(_roll, side * roll * w, k)
	# Vodka (#786): the view rolls and rises slowly, walking or not. The camera tilt setting turns it off too.
	var drunk: Dictionary = GameData.load_data("health")["PAINKILLER"]
	_sway = move_toward(_sway, minf(sway_deg, MAX_ROLL_DEG) if tilt_on else 0.0, float(drunk["swayEase"]) * delta)
	_sway_t += delta * TAU * float(drunk["swayHz"])
	var swing := _sway / maxf(sway_deg, 0.001) if sway_deg > 0.0 else 0.0
	cam_roll = _roll + deg_to_rad(_sway) * sin(_sway_t)
	cam_y = _y + sway_dip * clampf(swing, 0.0, 1.0) * sin(_sway_t * 1.7) * scale
