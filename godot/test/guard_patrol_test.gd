# Headless test of the patrolling guards in depot 6 (#538, scripts/npc/guard_patrol.gd, scripts/depot6/depot6_guards.gd).
#   godot --headless --path godot -s res://test/guard_patrol_test.gd
# Checks: guards spawn from data/depot6/guards.json after the navmesh is baked (and the count / enabled switches work on the
# data); with real physics frames they start walking; then the loop is run by hand at fixed steps (no waiting): every guard
# gets to EVERY point of his route within a time budget, stays on the ground, never jumps, never gets stuck; the pause shows
# the look-around pose and the walk the walk pose with the torch on; and the brain API (go_to, stop, resume_route, is_arrived)
# works. Prints "GUARD PATROL OK" (exit 0) or "GUARD PATROL FAIL: <reason>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const TIMEOUT_MS := 40000

var _fails: Array[String] = []
var _b: Node3D
var _poses := {}  # guard id -> {"walk": n, "look_around": n} frames seen in each pose while on the route

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _finish() -> void:
	if _fails.is_empty():
		print("GUARD PATROL OK")
		quit(0)
	else:
		for f in _fails:
			printerr("GUARD PATROL FAIL: " + f)
		quit(1)

func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

func _run() -> void:
	var cfg := GameData.load_data("depot6/guards")
	var list: Array = cfg["guards"]
	_check(list.size() >= 1, "guards.json lists no guards")
	for d in list:
		_check(d.has("follows") or (d["route"] as Array).size() >= 3, "guard %s has fewer than 3 route points" % d["id"])
	Depot6Guards.place_seed = 538   # the places are drawn every raid (#1117): the same draw every run
	_b = (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(_b)
	var t0 := Time.get_ticks_msec()
	while not _b.guards.done and Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		await physics_frame
	_check(_b.guards.done, "the guards were not spawned after %d ms" % TIMEOUT_MS)
	var guards: Array = _b.guards.guards
	var want := mini(int(cfg["count"]), list.size()) if bool(cfg["enabled"]) else 0
	_check(guards.size() == want, "%d guards spawned, guards.json asks for %d" % [guards.size(), want])
	_check(guards.size() > 0, "no guard spawned (switch them on in guards.json)")
	if guards.is_empty() or not _fails.is_empty():
		_finish()
		return
	# 1. real physics frames: they walk by themselves (a drawn start may be a point with a pause of up to 5 s).
	# A follower (#1105) has no loop to complete: test/guard_duo_test.gd walks him.
	var walkers: Array = guards.filter(func(g: GuardPatrol) -> bool: return not g.follower)
	var before: Array = []
	for g in walkers:
		before.append(g.global_position)
		_check(g.is_in_group("guard"), "%s is not in the group 'guard'" % g.guard_id)
		_check(g.model.is_torch_on() == bool(cfg["night"]), "%s: torch is %s at night=%s" % [g.guard_id, g.model.is_torch_on(), cfg["night"]])
	for i in 420:
		await physics_frame
	for i in walkers.size():
		var moved := _flat(walkers[i].global_position, before[i])
		_check(moved > 0.5, "guard %s moved only %.2f m in 420 physics frames" % [walkers[i].guard_id, moved])
	# 2. the whole loop by hand, fixed steps.
	var dt := 1.0 / float(Engine.physics_ticks_per_second)
	var nav: Depot6Nav = _b.nav
	var budgets := {}
	for duo in _b.guards.duos:
		duo.set_physics_process(false)
	for g in walkers:
		g.resume_route(false)   # the young one of the pair may be standing, waiting for the old one
		g.drive_enabled = false
		g.visits.clear()
		g.stuck_count = 0
		_poses[g.guard_id] = {"walk": 0, "look_around": 0}
		budgets[g.guard_id] = _budget(g, nav)
	var longest := 0.0
	for g in walkers:
		longest = maxf(longest, budgets[g.guard_id])
	var steps := int(longest / dt)
	var max_y := -INF
	var min_y := INF
	var max_jump := 0.0
	var done_at := -1
	for s in steps:
		var all_done := true
		for g in walkers:
			var p0: Vector3 = g.global_position
			g.step(dt)
			g.model.advance(dt)
			max_jump = maxf(max_jump, _flat(g.global_position, p0) / dt)
			max_y = maxf(max_y, g.global_position.y)
			min_y = minf(min_y, g.global_position.y)
			var st: String = g.model.get_state()
			if _poses[g.guard_id].has(st):
				_poses[g.guard_id][st] += 1
			for i in g.route.size():
				if int(g.visits.get(i, 0)) < 1:
					all_done = false
		if all_done:
			done_at = s
			break
	for g in walkers:
		for i in g.route.size():
			_check(int(g.visits.get(i, 0)) >= 1, "guard %s never reached point %d %s in %.0f s" % [g.guard_id, i, g.route[i].pos, longest])
		_check(g.stuck_count == 0, "guard %s got stuck %d times" % [g.guard_id, g.stuck_count])
		_check(_poses[g.guard_id]["walk"] > 100, "guard %s walked in pose 'walk' only %d frames" % [g.guard_id, _poses[g.guard_id]["walk"]])
		var has_pause := false
		for p in g.route:
			has_pause = has_pause or float(p.pause) > 0.0
		_check(not has_pause or _poses[g.guard_id]["look_around"] > 100, "guard %s never showed the look-around pose" % g.guard_id)
		_check(g.model.speed_scale > 0.3 and g.model.speed_scale < 3.0, "guard %s animation speed %.2f is odd" % [g.guard_id, g.model.speed_scale])
	_check(max_y < 0.6 and min_y > -0.5, "a guard left the ground: y from %.2f to %.2f" % [min_y, max_y])
	_check(max_jump < 4.0, "a guard moved %.1f m/s in one step (a jump?)" % max_jump)
	print("GUARD PATROL loop: %d guards, all points reached after %.0f s (budget %.0f s), y %.2f..%.2f, fastest step %.2f m/s, poses %s" % [walkers.size(), done_at * dt, longest, min_y, max_y, max_jump, str(_poses)])
	# 3. the brain's API on the first guard.
	await _test_api(guards[0], nav, dt)
	_finish()

# Seconds a lap should take: the walking length of every leg over the mesh + the pauses, with generous slack.
func _budget(g: GuardPatrol, nav: Depot6Nav) -> float:
	var secs := 0.0
	var n: int = g.route.size()
	for i in n:
		var a: Vector3 = g.route[i].pos
		var b: Vector3 = g.route[(i + 1) % n].pos
		var p := nav.path(a, b)
		_check(p.size() > 1, "guard %s: no path from point %d to point %d" % [g.guard_id, i, (i + 1) % n])
		var len_ := 0.0
		for k in range(1, p.size()):
			len_ += p[k - 1].distance_to(p[k])
		var end := p[p.size() - 1] if p.size() > 0 else Vector3(INF, 0, INF)
		_check(_flat(end, b) < 1.0, "guard %s: point %d %s is %.1f m off the walkable mesh" % [g.guard_id, (i + 1) % n, b, _flat(end, b)])
		secs += len_ / g.walk_speed + float(g.route[i].pause) + 1.5  # 1.5 s per leg for turning
	return secs * 1.5 + 20.0

func _test_api(g: GuardPatrol, nav: Depot6Nav, dt: float) -> void:
	var here: Vector3 = g.global_position
	# a point about 8 m away on the mesh
	var target := Vector3.INF
	for off in [Vector2(8, 0), Vector2(-8, 0), Vector2(0, 8), Vector2(0, -8)]:
		var q := Vector3(here.x + off.x, 0.0, here.z + off.y)
		var cp := NavigationServer3D.map_get_closest_point(nav.region.get_navigation_map(), q)
		if _flat(cp, q) < 0.3 and nav.path(here, cp).size() > 1:
			target = cp
			break
	_check(target != Vector3.INF, "no free point 8 m from guard %s to test go_to" % g.guard_id)
	if target == Vector3.INF:
		return
	var seen := [false]
	g.arrived.connect(func(): seen[0] = true)
	g.go_to(target, true)
	_check(g.get_state() == "goto" and not g.is_arrived(), "go_to did not start a trip")
	_check(g.model.get_state() == "run", "go_to(run) does not play the run pose")
	for s in int(60.0 / dt):
		g.step(dt)
		g.model.advance(dt)
		if g.is_arrived():
			break
	_check(g.is_arrived() and seen[0], "go_to never arrived (signal %s)" % seen[0])
	_check(_flat(g.global_position, target) < 0.9, "go_to stopped %.2f m from the point" % _flat(g.global_position, target))
	_check(g.get_state() == "hold" and g.model.get_state() == "idle", "after arriving he should stand idle, he is %s / %s" % [g.get_state(), g.model.get_state()])
	for s in 90:   # from a flat-out run (4.6 m/s, 4 m/s²) he needs 1.2 s to come to rest
		g.step(dt)
	_check(Vector2(g.velocity.x, g.velocity.z).length() < 0.05, "he did not stand still after stop")
	g.stop()
	_check(g.get_state() == "hold", "stop() did not hold him")
	g.resume_route(true)
	_check(g.get_state() == "patrol" and g.model.get_state() == "walk", "resume_route did not send him back to the beat (%s / %s)" % [g.get_state(), g.model.get_state()])
	g.set_running(true)
	_check(g.model.get_state() == "run", "set_running(true) did not play the run pose")
	g.set_running(false)
	for s in int(5.0 / dt):
		g.step(dt)
	_check(_flat(g.global_position, here) > 0.5 or g.visits.size() > 0, "he did not move after resume_route")
