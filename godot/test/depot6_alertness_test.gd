# Headless test of the depot's shared alertness (#1131, scripts/depot6/depot6_alertness.gd), stepped BY HAND with real guards
# and brains on a flat floor.
#   godot --headless --path godot -s res://test/depot6_alertness_test.gd
# Checks: (1) thresholds, time alone stops at 45 and reaches level 2 at 17.5 minutes; (2) check and chase points and their
# cooldown; (3) the effects come 4 s after the sign and the multipliers are capped; (4) 3 -> 2 after 90 s quiet, never 1;
# (5) a new place starts at zero.
# Prints "DEPOT6 ALERTNESS OK" (exit 0) or "DEPOT6 ALERTNESS FAIL: <reason>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")

class Lamps extends Node:
	var calls: Array = []   # [level, instant]
	func wake(level: int, instant: bool) -> void:
		calls.append([level, instant])

# What depot6_guards.gd needs of the builder: a walkable mesh that says it is ready.
class FakeBuilder extends Node3D:
	var nav := Depot6Nav.new()
	func _notification(what: int) -> void:
		if what == NOTIFICATION_PREDELETE:
			nav.free()   # never in the tree

var _fails: Array[String] = []
var _lamps := Lamps.new()
var _gs: Depot6Guards
var _a: Depot6Alertness
var _builder: FakeBuilder

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _floor() -> void:
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(400, 1, 400)
	cs.shape = bs
	b.add_child(cs)
	b.position = Vector3(0, -0.5, 0)
	root.add_child(b)
	var nm := NavigationMesh.new()
	nm.vertices = PackedVector3Array([Vector3(-200, 0, -200), Vector3(200, 0, -200), Vector3(200, 0, 200), Vector3(-200, 0, 200)])
	nm.add_polygon(PackedInt32Array([0, 1, 2, 3]))
	var region := NavigationRegion3D.new()
	region.navigation_mesh = nm
	root.add_child(region)
	var map := root.get_world_3d().navigation_map
	var at := Vector3(13, 0, 32)
	for i in 600:
		if NavigationServer3D.map_get_iteration_id(map) > 0 and NavigationServer3D.map_get_closest_point(map, at).distance_to(at) < 1.0:
			return
		await physics_frame

# A new "raid": the real guards on the flat floor, everything stepped by hand.
func _new_depot() -> void:
	if _builder != null:
		_builder.free()
	_builder = FakeBuilder.new()
	_builder.nav.ready_ok = true
	root.add_child(_builder)
	_gs = Depot6Guards.new()
	_gs.start(_builder)
	for g in _gs.guards:
		g.drive_enabled = false
	for br in _gs.brains:
		br.set_physics_process(false)
		br.cfg["arrivalGrace"] = 0.0
		br.tick(1.0 / 60.0, [])   # one step of age
	for d in _gs.duos:
		d.set_physics_process(false)
	_a = _gs.alertness
	if _a != null:
		_a.set_physics_process(false)
	_lamps.calls.clear()
	await physics_frame

func _run() -> void:
	Depot6Guards.dog_chance_override = 0.0
	Depot6Guards.roll_places = false
	await process_frame
	await _floor()
	root.add_child(_lamps)
	_lamps.add_to_group(Depot6Alertness.LAMPS)
	await _new_depot()
	_check(_a != null and _gs.brains.size() == 4, "no alertness node / not 4 brains")
	if _fails.is_empty():
		await _time()
		await _points()
		await _effects()
		await _calm_down()
		await _reset()
	if _fails.is_empty():
		print("DEPOT6 ALERTNESS OK")
		quit(0)
	else:
		for f in _fails:
			printerr("DEPOT6 ALERTNESS FAIL: " + f)
		quit(1)

# `seconds` of the alertness node alone, in steps of `dt`.
func _wait(seconds: float, dt := 0.1) -> void:
	for i in roundi(seconds / dt):
		_a.tick(dt)

# ---- 1. time ---------------------------------------------------------------------------------------------------

func _time() -> void:
	_check(_a.level == 1 and _a.meter == 0.0, "a new raid: level %d, meter %f" % [_a.level, _a.meter])
	_wait(17.0 * 60.0, 1.0)
	_check(_a.level == 1 and absf(_a.meter - 34.0) < 0.1, "after 17 min: level %d, meter %.2f" % [_a.level, _a.meter])
	_wait(30.0, 1.0)
	_check(_a.level == 2, "after 17.5 min: level %d, meter %.3f" % [_a.level, _a.meter])
	_check(_lamps.calls == [[2, false]], "lamps at level 2: %s" % str(_lamps.calls))
	_wait(30.0 * 60.0, 1.0)
	_check(_a.level == 2 and absf(_a.meter - 45.0) < 0.001, "time alone: level %d, meter %.2f, want 2 and 45" % [_a.level, _a.meter])
	await _new_depot()
	_a.trace(34.9, Vector3.ZERO)
	_check(_a.level == 1, "34.9 is level %d" % _a.level)
	_a.trace(0.1, Vector3.ZERO)
	_check(_a.level == 2, "35 is level %d" % _a.level)
	_a.trace(34.9, Vector3.ZERO)
	_check(_a.level == 2, "69.9 is level %d" % _a.level)
	_a.trace(0.1, Vector3.ZERO)
	_check(_a.level == 3, "70 is level %d" % _a.level)

# ---- 2. points of checks and chases ---------------------------------------------------------------------------

func _points() -> void:
	await _new_depot()
	var br: GuardBrain = _gs.brains[0]
	var other: GuardBrain = _gs.brains[1]
	var at := br.guard.global_position + Vector3(5, 0, 0)
	br.send_to_check(at)
	_a.tick(0.01)
	_check(absf(_a.meter - 8.0) < 0.01, "a check: meter %.2f, want 8" % _a.meter)
	_check(_a.last_trace.distance_to(at) < 0.1, "trace of the check at %s, want %s" % [_a.last_trace, at])
	for i in 3:   # one long noise: check, give up, check again within 20 s
		br.set_state("return")
		br.send_to_check(at)
		_wait(5.0)
	_check(_a.meter < 8.6, "the same guard again within 20 s: meter %.2f" % _a.meter)
	other.send_to_check(at)
	_a.tick(0.01)
	_check(absf(_a.meter - 16.5) < 0.2, "another guard's check: meter %.2f, want 16.5" % _a.meter)
	_wait(6.0)
	br.set_state("return")
	br.send_to_check(at)
	_a.tick(0.01)
	_check(absf(_a.meter - 24.7) < 0.2, "after 20 s the same guard counts again: meter %.2f, want 24.7" % _a.meter)
	await _new_depot()
	br = _gs.brains[0]
	br._last_seen_pos = Vector3(4, 0, 4)
	br.set_state("chase")
	_a.tick(0.01)
	_check(absf(_a.meter - 25.0) < 0.01 and _a.last_trace == Vector3(4, 0, 4), "a chase: meter %.2f at %s" % [_a.meter, _a.last_trace])
	br.set_state("search")
	br.set_state("chase")
	_a.tick(0.01)
	_check(_a.meter < 25.1, "the same chase again: meter %.2f" % _a.meter)

# ---- 3. the sign first, the effect after ----------------------------------------------------------------------

func _effects() -> void:
	await _new_depot()
	var br: GuardBrain = _gs.brains[0]
	var duo: GuardDuo = _gs.duos[0]
	_a.trace(35.0, Vector3.ZERO)
	_check(_a.level == 2 and _lamps.calls == [[2, false]], "the sign: level %d, lamps %s" % [_a.level, _lamps.calls])
	_wait(3.9)
	_check(br.watch_hear == 1.0 and br.watch_view == 1.0 and duo.smoke_gap == 1.0, "the effect came before 4 s")
	_wait(0.2)
	_check(absf(br.hear_mult() - 1.15) < 0.001 and absf(br.view_mult() - 1.1) < 0.001 and duo.smoke_gap == 2.0 and not duo.smoke_ban,
		"level 2 effects: hear %.3f view %.3f smoke x%.1f" % [br.hear_mult(), br.view_mult(), duo.smoke_gap])
	br.alert_left = 10.0
	_check(absf(br.hear_mult() - 1.495) < 0.001 and absf(br.view_mult() - 1.25) < 0.001, "jumpy + level 2: hear %.3f view %.3f" % [br.hear_mult(), br.view_mult()])
	_a.raise_to(3, Vector3.ZERO)
	_wait(4.1)
	_check(_a.level == 3 and absf(br.hear_mult() - 1.5) < 0.001 and absf(br.view_mult() - 1.25) < 0.001,
		"caps: hear %.3f view %.3f, want 1.5 and 1.25" % [br.hear_mult(), br.view_mult()])
	br.alert_left = 0.0
	_check(absf(br.hear_mult() - 1.3) < 0.001 and absf(br.view_mult() - 1.15) < 0.001 and br.watch_chase == 1.5 and duo.smoke_ban,
		"level 3 effects: hear %.3f view %.3f chase x%.1f ban %s" % [br.hear_mult(), br.view_mult(), br.watch_chase, duo.smoke_ban])
	# The ear really is better: a noise just out of reach before is heard now.
	var reach := float(br.cfg["hearRunning"])
	var far := br.guard.eye_position() + Vector3(0, -br.guard.eye_position().y, reach * 1.2)
	br.watch_hear = 1.0
	_check(not br.hear_point(far, 1.0), "calm, he heard a noise at 1.2 x his range")
	br.watch_hear = 1.3
	_check(br.hear_point(far, 1.0), "alarmed, he did not hear a noise at 1.2 x his range")

# ---- 4. relief -------------------------------------------------------------------------------------------------

func _calm_down() -> void:
	await _new_depot()
	_a.raise_to(3, Vector3.ZERO)
	_wait(60.0)
	_a.trace(0.0, Vector3.ZERO)
	_wait(89.0)
	_check(_a.level == 3, "a trace did not restart the 90 s")
	_wait(1.5)
	_check(_a.level == 2 and absf(_a.meter - 55.0) < 0.001, "after 90 s quiet: level %d, meter %.2f" % [_a.level, _a.meter])
	_check(_lamps.calls == [[3, false], [2, false]], "lamps 3 then 2: %s" % str(_lamps.calls))
	_wait(30.0 * 60.0, 1.0)
	_check(_a.level == 2 and absf(_a.meter - 55.0) < 0.001, "half an hour later: level %d, meter %.2f (never 1, time adds nothing)" % [_a.level, _a.meter])

# ---- 5. a new raid ---------------------------------------------------------------------------------------------

func _reset() -> void:
	await _new_depot()
	_a.raise_to(3, Vector3.ONE)
	_wait(5.0)
	await _new_depot()
	var br: GuardBrain = _gs.brains[0]
	_check(_a.level == 1 and _a.meter == 0.0 and br.watch_hear == 1.0 and br.watch_chase == 1.0 and not _gs.duos[0].smoke_ban,
		"a new place: level %d, meter %f, hear x%.2f" % [_a.level, _a.meter, br.watch_hear])
