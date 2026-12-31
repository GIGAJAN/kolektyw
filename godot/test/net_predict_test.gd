# A friend's figure between two poses (#1186): net_avatar.gd aims where he should be by now. Poses are fed straight
# into a NetAvatar and its frames are stepped by hand (1/60 s), so there is no line and no clock: every 6 or 7 frames
# (10 a second; at 60 fps net_avatars.gd really manages every 7th), arriving a frame late.
#   godot --headless --path godot -s res://test/net_predict_test.gd
# Prints "NET PREDICT OK" (exit 0) or "NET PREDICT FAIL: <reason>" (exit 1).
extends SceneTree

const DT := 1.0 / 60.0
const RUN := 5.0      # m/s
const LATE := 1       # frames on the way

var _fails: Array[String] = []

func _initialize() -> void:
	_go.call_deferred()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _figure() -> NetAvatar:
	var a := NetAvatar.new()
	a.setup(2, "Kolega", 0)
	a.in_my_place = true
	root.add_child(a)
	a.set_process(false)   # stepped by hand
	return a

# Steps the figure for `frames` frames. `truth` (frame -> Vector3) is where he really is, a pose leaves every
# `every` frames from `phase` on unless `lost` says so. Returns the figure's position after each frame.
func _feed(a: NetAvatar, frames: int, every: int, phase: int, truth: Callable, lost := Callable()) -> PackedVector3Array:
	var seen := PackedVector3Array()
	var sent := 0
	for f in frames:
		var from := f - LATE
		if from >= 0 and posmod(from - phase, every) == 0:
			if lost.is_null() or not lost.call(sent):
				a.apply_pose("depot", truth.call(from), 0.0, false)
			sent += 1
		a._process(DT)
		seen.append(a.position)
	return seen

func _straight(f: int) -> Vector3:
	return Vector3(RUN * DT * f, 0.0, 0.0)

func _go() -> void:
	var cfg: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/net.json"))["NET"]
	var cap := float(cfg["predictMaxS"])
	for every: int in [6, 7]:
		_run_and_stop(every)
		_three_lost(every)
		_dropped(every, cap)
	_teleport()
	_saddle()
	_standing()
	_turning_on_the_spot()
	_lossy_bike()
	_landing()
	if _fails.is_empty():
		print("NET PREDICT OK")
		quit(0)
	else:
		for f in _fails:
			print("NET PREDICT FAIL: " + f)
		quit(1)

# a, b: a run in a straight line, then a dead stop at every moment there is between two poses.
func _run_and_stop(every: int) -> void:
	var trail := 0.0
	var over := 0.0
	var rest := 0.0
	for phase in every:
		var a := _figure()
		var stop := 180
		var truth := func(f: int) -> Vector3: return _straight(mini(f, stop))
		var seen := _feed(a, stop + 120, every, phase, truth)
		for f in range(60, stop):
			trail = maxf(trail, (truth.call(f) as Vector3).distance_to(seen[f]))
		for f in range(stop, seen.size()):
			over = maxf(over, seen[f].x - _straight(stop).x)
			if f >= stop + 36:
				rest = maxf(rest, _straight(stop).distance_to(seen[f]))
		a.free()
	_check(trail <= 0.25, "a, pose every %d frames: a run at %.0f m/s trails by %.3f m" % [every, RUN, trail])
	_check(over <= 0.5 and rest <= 0.1, "b, pose every %d frames: after a dead stop %.3f m past the spot, %.3f m off 0.6 s later" % [every, over, rest])
	print("OK a, b: pose every %d frames: a run at %.0f m/s trails by at most %.3f m; a dead stop goes %.3f m past, within %.3f m from 0.6 s on" % [every, RUN, trail, over, rest])

# c: three poses in a row lost while running.
func _three_lost(every: int) -> void:
	var a := _figure()
	var seen := _feed(a, 300, every, 0, _straight, func(n: int) -> bool: return n >= 15 and n < 18)
	var step := 0.0
	var trail := 0.0
	for f in range(61, seen.size()):
		step = maxf(step, seen[f].distance_to(seen[f - 1]))
		trail = maxf(trail, _straight(f).distance_to(seen[f]))
	a.free()
	_check(step <= 0.3, "c, pose every %d frames: three poses lost and the figure jumps %.3f m in a frame" % [every, step])
	print("OK c: pose every %d frames: three poses in a row lost: at most %.3f m in one frame (a run is %.3f), trail up to %.2f m" % [every, step, RUN * DT, trail])

# f: the line drops while he runs.
func _dropped(every: int, cap: float) -> void:
	var a := _figure()
	var last := [Vector3.ZERO]
	var seen := _feed(a, 90 + 360, every, 0, func(f: int) -> Vector3:
		if f < 90:
			last[0] = _straight(f)
		return _straight(f), func(n: int) -> bool: return n * every >= 90)
	var far: float = seen[seen.size() - 1].x - (last[0] as Vector3).x
	var crept := seen[90 + 60].distance_to(seen[seen.size() - 1])
	_check(far >= 0.0 and far <= cap * RUN + 0.01 and crept < 0.001 and not a.is_shown(),
			"f, pose every %d frames: line dropped: %.3f m past the last pose, still moving %.4f m, shown %s" % [every, far, crept, a.is_shown()])
	print("OK f: pose every %d frames: no pose for 5 s: he stops %.3f m past the last one (cap %.2f) and stays (%.4f m), then is hidden" % [every, far, cap * RUN, crept])
	a.free()

# d: a teleport of 10 m is no speed.
func _teleport() -> void:
	var a := _figure()
	var there := Vector3(10.0, 0.0, 0.0)
	var seen := _feed(a, 240, 6, 0, func(f: int) -> Vector3: return Vector3.ZERO if f < 60 else there)
	var far := 0.0
	var back := 0.0
	for f in range(1, seen.size()):
		far = maxf(far, seen[f].x - there.x)
		back = maxf(back, seen[f - 1].x - seen[f].x)
	var vel: Vector3 = a.get("_vel")
	_check(vel == Vector3.ZERO and far <= 0.0 and back <= 0.0 and seen[seen.size() - 1].distance_to(there) < 0.01,
			"d: after a teleport: speed %s, %.3f m past, %.3f m back" % [vel, far, back])
	print("OK d: a 10 m teleport: no speed taken from it, %.3f m past the spot, the figure eases there as before" % far)
	a.free()

# The step into the saddle is no speed either: the room says he got on before the pose from the saddle arrives.
func _saddle() -> void:
	var a := _figure()
	var to := Vector3(1.1, 0.0, 0.0)
	var past := 0.0
	for f in 180:
		if f == 60:
			a.set_riding(true)
		if f % 7 == 0:
			a.apply_pose("depot", Vector3.ZERO if f < 60 else to, 0.0, false)
		a._process(DT)
		past = maxf(past, a.position.x - to.x)
	_check(past <= 0.001, "a 1.1 m step into the saddle carries the figure %.3f m past" % past)
	print("OK: a 1.1 m step into the saddle: %.3f m past" % past)
	a.free()

# e: standing still he must not move at all: a crouching friend is a step.
func _standing() -> void:
	var a := _figure()
	var at := Vector3(3.0, 0.2, -4.0)
	var seen := _feed(a, 181, 7, 0, func(_f: int) -> Vector3: return at)
	var moved := 0.0
	for f in range(LATE, seen.size()):
		moved = maxf(moved, seen[f].distance_to(at))
	_check(moved < 0.0005, "e: standing for 3 s the figure moved %.4f m" % moved)
	print("OK e: standing for 3 s: the figure moves %.3f m" % moved)
	a.free()

# A flick of the mouse while standing must not spin him past.
func _turning_on_the_spot() -> void:
	var a := _figure()
	var past := 0.0
	for f in 120:
		if f % 6 == 0:
			a.apply_pose("depot", Vector3.ZERO, 0.0 if f < 60 else PI * 0.5, false)
		a._process(DT)
		past = maxf(past, a.rotation.y - PI * 0.5)
	_check(past <= 0.001, "a quarter turn on the spot overshoots by %.1f deg" % rad_to_deg(past))
	print("OK: a quarter turn on the spot: %.1f deg past" % rad_to_deg(past))
	a.free()

# The bike at full speed with the gaps the host's line had in net_bike_test (1 and 3 poses apart by turns).
func _lossy_bike() -> void:
	var a := _figure()
	var bike := func(f: int) -> Vector3: return Vector3(5.5 * DT * f, 0.0, 0.0)
	var seen := _feed(a, 300, 7, 0, bike, func(n: int) -> bool: return n % 4 == 2 or n % 4 == 3)
	var trail := 0.0
	for f in range(60, seen.size()):
		trail = maxf(trail, (bike.call(f) as Vector3).distance_to(seen[f]))
	a.free()
	_check(trail <= 0.8, "5.5 m/s with two of every four poses lost: the figure trails by %.3f m" % trail)
	print("OK: 5.5 m/s with two of every four poses lost: trail up to %.2f m" % trail)

# A jump on the spot, at every moment there is between two poses: his box is a step others stand on, so landing he must
# not be guessed on down through the floor.
func _landing() -> void:
	var dip := 0.0
	for phase in 7:
		var j := _figure()
		var hop := func(f: int) -> Vector3:
			var t := maxf(0.0, (f - 60) * DT)
			return Vector3(0.0, maxf(0.0, 4.2 * t - 4.9 * t * t), 0.0)
		for p: Vector3 in _feed(j, 200, 7, phase, hop):
			dip = maxf(dip, -p.y)
		j.free()
	_check(dip <= 0.02, "a jump on the spot: the figure dips %.3f m under the floor on landing" % dip)
	print("OK: a jump on the spot: the figure dips %.3f m under the floor on landing" % dip)
