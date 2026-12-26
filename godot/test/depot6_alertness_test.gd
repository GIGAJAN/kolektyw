# Headless test of the depot's shared alertness (#1131, scripts/depot6/depot6_alertness.gd), stepped BY HAND with real guards
# and brains on a flat floor.
#   godot --headless --path godot -s res://test/depot6_alertness_test.gd
# Checks: (1) thresholds, time alone stops at 45 and reaches level 2 at 17.5 minutes; (2) check and chase points and their
# cooldown; (3) the effects come 4 s after the sign and the multipliers are capped; (4) 3 -> 2 after 90 s quiet, never 1;
# (5) a new place starts at zero; (6) a missing piece of scrap is noticed once, in sight, within 8 m, not through a wall and
# not a dropped one, with the real pickup and cable code; (7) at level 3 two round-leaders take the rounds nearest to the last
# trace and go back to their own at level 2; (8) the signs: far sounds that no guard hears, the lines; (9) a joint raid: a guest
# who comes late gets the level at once without a sound, then every change, and his lamps are called.
# Prints "DEPOT6 ALERTNESS OK" (exit 0) or "DEPOT6 ALERTNESS FAIL: <reason>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const Pickup := preload("res://scripts/pickup_item.gd")
const Cable := preload("res://scripts/cable_run.gd")
const NetScript := preload("res://scripts/net.gd")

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
		await _gaps()
		await _hooks()
		await _routes()
		await _signs()
		await _cost()
	if _fails.is_empty():
		await _joint()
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
	_check(absf(br.hear_mult() - 1.3) < 0.001 and absf(br.view_mult() - 1.2) < 0.001 and duo.smoke_gap == 2.0 and not duo.smoke_ban,
		"level 2 effects: hear %.3f view %.3f smoke x%.1f" % [br.hear_mult(), br.view_mult(), duo.smoke_gap])
	br.alert_left = 10.0
	_check(absf(br.hear_mult() - 1.69) < 0.001 and absf(br.view_mult() - 1.38) < 0.001, "jumpy + level 2: hear %.3f view %.3f" % [br.hear_mult(), br.view_mult()])
	_a.raise_to(3, Vector3.ZERO)
	_wait(4.1)
	_check(_a.level == 3 and absf(br.hear_mult() - 1.8) < 0.001 and absf(br.view_mult() - 1.5) < 0.001,
		"caps: hear %.3f view %.3f, want 1.8 and 1.5" % [br.hear_mult(), br.view_mult()])
	br.alert_left = 0.0
	_check(absf(br.hear_mult() - 1.6) < 0.001 and absf(br.view_mult() - 1.35) < 0.001 and br.watch_chase == 1.75 and duo.smoke_ban,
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

# ---- 6. missing scrap ------------------------------------------------------------------------------------------

func _wall(at: Vector3, size: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	b.add_child(cs)
	b.position = at
	root.add_child(b)
	return b

# Kaban stands at the origin of a clear corner of the floor looking toward -Z, his gaze not swaying.
func _stand(br: GuardBrain) -> void:
	br.guard.global_position = Vector3(150.0, 0.0, 150.0)
	br.guard.rotation.y = 0.0
	br.guard.stop()
	br.cfg["coneSway"] = 0.0

func _gaps() -> void:
	await _new_depot()
	var br: GuardBrain = _gs.brains[0]
	_stand(br)
	var me := br.guard.global_position
	var near := me + Vector3(0.0, 0.15, -6.0)
	_a.scrap_taken("depot|far", me + Vector3(0.0, 0.15, -8.5), 20.0)
	_a.scrap_taken("depot|behind", me + Vector3(0.0, 0.15, 5.0), 20.0)
	_a.scrap_taken("depot|side", me + Vector3(6.0, 0.15, -2.0), 20.0)
	_a.scrap_taken("depot|walled", near, 20.0)
	var wall := _wall(me + Vector3(0.0, 1.5, -3.0), Vector3(6.0, 3.0, 0.3))
	await physics_frame
	await physics_frame
	_wait(3.0)
	_check(_a.meter < 0.2 and br.gawk_left == 0.0, "noticed a gap he cannot see: meter %.2f" % _a.meter)
	wall.free()
	await physics_frame
	await physics_frame
	_wait(0.6)
	_check(absf(_a.meter - 10.0) < 0.2 and br.gawk_left > 2.0, "20 kg at 6 m: meter %.2f, stands %.1f s" % [_a.meter, br.gawk_left])
	_check(br.state == "patrol" and br.guard.get_state() == "hold" and br.spot == 0.0 and br.hear == 0.0 and br._about == null,
		"looking at a gap: state %s / %s, spot %.2f" % [br.state, br.guard.get_state(), br.spot])
	_check(br._say != null and br._say.visible, "he says nothing about it")
	for i in 40:   # 4 s of brain: he looks, then goes on
		br.tick(0.1, [])
	_check(br.gawk_left == 0.0 and br.state == "patrol" and br.guard.get_state() != "hold", "after 3 s: %s, gawk %.1f" % [br.guard.get_state(), br.gawk_left])
	# Once for the whole crew: told again (net_take and net_gone both), and another man in front of it.
	_a.scrap_taken("depot|walled", near, 20.0)
	_stand(br)
	_stand(_gs.brains[1])
	_wait(3.0)
	_check(_a.meter < 10.2 + 3.0 * 2.0 / 60.0 and _a._gaps.size() == 3, "counted twice: meter %.2f" % _a.meter)
	_check(absf(_a.gap_points(1.0) - 3.0) < 0.001 and absf(_a.gap_points(0.2) - 3.0) < 0.001 and absf(_a.gap_points(40.0) - 10.0) < 0.001
		and absf(_a.gap_points(10.5) - 6.5) < 0.001, "gap points are not 3..10 by weight")
	# Not while he is busy, and a cigarette shortens how far.
	await _new_depot()
	br = _gs.brains[0]
	_stand(br)
	br.set_state("search")
	_a.scrap_taken("depot|x", br.guard.global_position + Vector3(0.0, 0.15, -6.0), 5.0)
	_wait(1.0)
	_check(_a.meter < 0.1, "noticed while searching")
	br.set_state("patrol")
	br.view_scale = 0.35
	_wait(1.0)
	_check(_a.meter < 0.2, "noticed 6 m away with a cigarette")
	br.view_scale = 1.0
	br.peace[1] = 5.0
	_wait(1.0)
	_check(_a.meter < 0.2, "noticed while bought")
	br.peace.clear()
	_wait(1.0)
	_check(_a.meter > 3.0, "not noticed when free again: meter %.2f" % _a.meter)

# The real pickup and cable tell the watch; a thrown-down thing does not.
func _piece(script: GDScript, item: String, spot: String, dropped := false) -> Node3D:
	var p: Node3D = script.new()
	p.set("item_id", item)
	p.set("spot_id", spot)
	p.set("place_id", "depot")
	if script == Pickup:
		p.set("dropped", dropped)
	root.add_child(p)
	return p

func _hooks() -> void:
	await _new_depot()
	root.get_node("GameState").state["bag"] = []
	var thing := _piece(Pickup, "extension_cord", "t1")
	thing.global_position = Vector3(3.0, 0.0, 4.0)
	_check(thing.call("net_take"), "the bag refused the piece")
	_check(_a._gaps.has("depot|t1") and (_a._gaps["depot|t1"]["pos"] as Vector3).distance_to(Vector3(3.0, 0.15, 4.0)) < 0.01, "a taken piece is not remembered: %s" % str(_a._gaps))
	var thrown := _piece(Pickup, "extension_cord", "d1", true)
	thrown.call("net_take")
	_piece(Pickup, "extension_cord", "d2", true).call("net_gone")
	_check(_a._gaps.size() == 1, "a dropped thing counts: %s" % str(_a._gaps.keys()))
	_piece(Pickup, "extension_cord", "t2").call("net_gone")   # a friend took it (the host's floor)
	_check(_a._gaps.has("depot|t2"), "a friend's take is not remembered")
	var cable := _piece(Cable, "extension_cord", "c1")
	cable.call("net_take")
	_check(_a._gaps.has("depot|c1") and (_a._gaps["depot|c1"]["pos"] as Vector3).y > 0.3, "a torn cable is not remembered: %s" % str(_a._gaps))
	_piece(Cable, "extension_cord", "c2").call("net_gone")
	_check(_a._gaps.has("depot|c2"), "a friend's cable is not remembered")
	_piece(Pickup, "extension_cord", "t1")   # given back: it lies there again
	_check(not _a._gaps.has("depot|t1"), "given back, still missing")

# ---- 7. searching rounds ---------------------------------------------------------------------------------------

func _near_round(route: Array, at: Vector3) -> float:
	var near := INF
	for p: Dictionary in route:
		near = minf(near, Vector2(p["pos"].x - at.x, p["pos"].z - at.z).length())
	return near

func _routes() -> void:
	await _new_depot()
	var own: Array = _gs.brains.map(func(b: GuardBrain) -> Array: return b.guard.route)
	var trace := Vector3(70.0, 0.0, 105.0)   # the wagon graveyard
	var men: Array = _gs.brains.filter(func(b: GuardBrain) -> bool: return not b.guard.follower)
	_check(men.size() == 3, "want 3 round-leaders, have %d" % men.size())
	men.sort_custom(func(a: GuardBrain, b: GuardBrain) -> bool: return a.guard.global_position.distance_to(trace) < b.guard.global_position.distance_to(trace))
	var busy: GuardBrain = men[0]
	_a.raise_to(3, trace)
	_check(_gs.brains.all(func(b: GuardBrain) -> bool: return b.gawk_left > 3.0), "nobody stopped to look round at the sign")
	for b: GuardBrain in _gs.brains:   # these brains are not ticked here: the look is over
		b.gawk_left = 0.0
	_wait(3.9)
	_check(_gs.brains.all(func(b: GuardBrain) -> bool: return b.guard.route == own[_gs.brains.find(b)]), "a round changed before 4 s")
	busy.set_state("search")
	var at: Vector3 = men[1].guard.global_position
	_wait(0.2)
	_check(busy.guard.route == own[_gs.brains.find(busy)], "a searching man got a new round at once")
	_check(men[1].guard.route != own[_gs.brains.find(men[1])] and men[1].guard.global_position == at, "the second man did not get one, or was moved")
	busy.set_state("return")
	_wait(0.2)
	var a: Array = busy.guard.route
	var b: Array = men[1].guard.route
	_check(a != own[_gs.brains.find(busy)] and a[0]["pos"] != b[0]["pos"], "not two different new rounds")
	var all: Array = GameData.load_data("depot6/guards")["pois"].map(func(p: Dictionary) -> float: return _near_round(GuardPatrol.parse_route(p["route"]), trace))
	all.sort()
	var got: Array = [_near_round(a, trace), _near_round(b, trace)]
	got.sort()
	_check(absf(got[0] - all[0]) < 0.01 and absf(got[1] - all[1]) < 0.01, "rounds %.1f / %.1f m from the trace, the nearest are %.1f / %.1f" % [got[0], got[1], all[0], all[1]])
	_check(men[2].guard.route == own[_gs.brains.find(men[2])], "the third man changed his round")
	_wait(95.0)
	_check(_a.level == 2, "not back to 2: %d" % _a.level)
	_wait(4.2)
	for i in _gs.brains.size():
		_check(_gs.brains[i].guard.route == own[i], "guard %d did not get his own round back" % i)

# What tick() costs with 10 unnoticed gaps and the 4 guards: out of everybody's reach, and the worst case, all in front of a
# man's eyes behind a wall (a ray each, every 0.5 s).
func _cost() -> void:
	for worst in [false, true]:
		await _new_depot()
		var men := _gs.brains
		for i in men.size():
			_stand(men[i])
			men[i].guard.global_position = Vector3(150.0 + 0.1 * i, 0.0, 150.0)
		var wall := _wall(Vector3(150.0, 1.5, 147.0), Vector3(8.0, 3.0, 0.3))
		await physics_frame
		await physics_frame
		for i in 10:
			_a.scrap_taken("depot|g%d" % i, Vector3(149.0 + 0.2 * i, 0.15, 144.0 if worst else 100.0), 5.0)
		var t0 := Time.get_ticks_usec()
		for i in 3600:
			_a.tick(1.0 / 60.0)
		var us := float(Time.get_ticks_usec() - t0) / 3600.0
		print("DEPOT6 ALERTNESS cost, 10 gaps (%s), 4 guards: %.1f us per tick" % ["behind a wall, rays" if worst else "far", us])
		_check(_a._gaps.size() == 10 and us < 500.0, "cost %.1f us, gaps left %d" % [us, _a._gaps.size()])
		wall.free()

# ---- 8. the signs ----------------------------------------------------------------------------------------------

func _said() -> Array:
	return _gs.brains.map(func(b: GuardBrain) -> String: return b._say.text if b._say != null and b._say.visible else "")

func _of(key: String, text: String) -> bool:
	return (GameData.load_data("guards")["GUARD_LINES"][key] as Array).any(func(l: Dictionary) -> bool: return l["ru"] == text)

func _signs() -> void:
	await _new_depot()
	var snd := _a.sound
	snd.set_process(false)
	_a.trace(35.0, Vector3.ZERO)
	_check(snd.queue.size() >= 6 and snd.queue.size() <= 8 and snd.queue.all(func(q: Dictionary) -> bool: return q["what"] == "bark"),
		"level 2: %d sounds, want 6-8 barks" % snd.queue.size())
	_check(_said().all(func(t: String) -> bool: return _of("wary", t)), "level 2 mutters: %s" % str(_said()))
	for b in _gs.brains:
		b._say.visible = false
	_a.trace(35.0, Vector3.ZERO)
	var rail: Array = snd.queue.duplicate()
	_check(rail.size() == 8 and rail.all(func(q: Dictionary) -> bool: return q["what"] == "rail"), "level 3: %d sounds, want 8 strokes" % rail.size())
	if rail.size() == 8:
		_check(absf(rail[5]["in"] - rail[4]["in"] - 2.0) < 0.01, "the answer after %.2f s" % (rail[5]["in"] - rail[4]["in"]))
		_check((rail[0]["pos"] as Vector3).distance_to(rail[5]["pos"]) > 30.0, "the answer comes from the same side")
	_check(_said().filter(func(t: String) -> bool: return _of("callOut", t)).size() == 1, "level 3 call: %s" % str(_said()))
	_wait(2.1)
	_check(_said().filter(func(t: String) -> bool: return _of("callBack", t)).size() == 1, "level 3 answer: %s" % str(_said()))
	# Far, wherever he stands.
	for at: Vector3 in [Vector3(31.5, 1.6, 33.0), Vector3(-90, 1.6, 100), Vector3(98, 1.6, -30), Vector3(0, 1.6, 150)]:
		for level in [2, 3]:
			snd.play(level, at)
			for q: Dictionary in snd.queue:
				var d := Vector2(q["pos"].x - at.x, q["pos"].z - at.z).length()
				_check(d > 29.9 and d < 50.1, "a sign %.1f m from the listener" % d)
	for i in 140:
		snd.tick(0.1)
	_check(snd.queue.is_empty(), "sounds left in the queue")
	_check(Depot6AlertSound.rail().data.size() > 40000, "no rail stream")
	_check(_gs.brains.all(func(b: GuardBrain) -> bool: return b.state == "patrol"), "a sign drew a guard")

# ---- 9. a joint raid -------------------------------------------------------------------------------------------

func _make(label: String) -> Node:
	var side := Node.new()
	side.name = label
	root.add_child(side)
	set_multiplayer(SceneMultiplayer.new(), NodePath("/root/" + label))
	var n: Node = NetScript.new()
	n.name = "Net"
	n.skip_upnp = true
	side.add_child(n)
	n.get_node("NetView").send_local = false
	return n

func _until(cond: Callable, seconds := 5.0) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end and not cond.call():
		await process_frame
	return cond.call()

func _side(net: Node) -> Depot6Guards:
	var builder := FakeBuilder.new()
	builder.nav.ready_ok = true
	net.get_parent().add_child(builder)
	var g := Depot6Guards.new()
	g.net_guards = net.guards_sync
	g.start(builder)
	for guard in g.guards:
		guard.drive_enabled = false
	for br in g.brains:
		br.set_physics_process(false)
	g.alertness.set_physics_process(false)
	return g

func _joint() -> void:
	_builder.free()
	_builder = null
	var h := _make("H")
	var c := _make("G1")
	var port := int(GameData.load_data("net")["NET"]["port"]) + 71
	_check(h.host("Janek", port) == OK, "host() failed")
	c.join("127.0.0.1:%d" % port, "Ola")
	_check(await _until(func(): return h.players.size() == 2 and c.players.size() == 2), "room did not fill")
	for n in [h, c]:
		n.raid.raid_place = "depot"
	var hg := _side(h)
	hg.alertness.raise_to(3, Vector3.ZERO)   # before the guest is in
	for i in 20:
		await process_frame
	_lamps.calls.clear()
	var cg := _side(c)
	cg.alertness.sound.set_process(false)
	_check(cg.alertness != null and not cg.alertness.thinking, "the guest counts for himself")
	_check(await _until(func(): return cg.alertness.level == 3), "a late guest has level %d, want 3" % cg.alertness.level)
	_check(_lamps.calls == [[3, true]], "late guest's lamps: %s" % str(_lamps.calls))
	_check(cg.alertness.sound.queue.is_empty(), "a late guest hears the sign")
	_lamps.calls.clear()
	for i in 950:
		hg.alertness.tick(0.1)   # 95 quiet seconds: back to 2
	_check(await _until(func(): return cg.alertness.level == 2), "the relief did not reach the guest: %d" % cg.alertness.level)
	hg.alertness.raise_to(3, Vector3.ZERO)
	_check(await _until(func(): return cg.alertness.level == 3), "the rise did not reach the guest: %d" % cg.alertness.level)
	_check(cg.alertness.sound.queue.size() == 8, "the guest's sign: %d strokes" % cg.alertness.sound.queue.size())
	_check(_lamps.calls.has([2, false]) and _lamps.calls.filter(func(x: Array) -> bool: return x == [3, false]).size() == 2,
		"lamps of host and guest: %s" % str(_lamps.calls))
	_check(cg.alertness.meter == 0.0, "the guest has a meter")
	for n in [c, h]:
		n.leave()
		n.get_parent().queue_free()
	await process_frame
