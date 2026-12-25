# Headless test of the second pair of guards (#1105, scripts/npc/guard_duo.gd) in the real depot 6, stepped BY HAND.
#   godot --headless --path godot -s res://test/guard_duo_test.gd
# Checks: (1) a whole lap: the old one trails, the young one waits, nobody gets stuck, neither comes near your start;
# (2) a noise by the old one sends the young one, the old one follows after joinAfter and stops short; (3) with the young one
# busy he checks himself; (4) reaction times of Kaban, Kapiszon and Musor to the same man; (5) from "join": stagger, chase,
# catch, peace, joinMax; (6) a smoke, and a loud noise ending it. Also prints what a brain tick costs.
# Prints "GUARD DUO OK" (exit 0) or "GUARD DUO FAIL: <reason>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const TIMEOUT_MS := 40000
const START := Vector2(31.5, 33.0)   # where you come into the depot

class FakePlayer extends Node3D:
	var stealth_visibility := 0.6
	var stealth_noise := 0.0
	var stealth_light := 0.6
	var stealth_move := "still"

class FakeRaid extends Node:
	var calls := 0
	func cuffed(_p: Node) -> void:
		calls += 1

# Hears every line, as NetGuards does.
class Hearer extends Node:
	var said: Array = []   # [guard id, key]
	func guard_said(g: Node, key := -1, _n := 0) -> void:
		said.append([g.guard_id, "cuff" if key < 0 else GuardDuo.LINE_KEYS[key]])

var _fails: Array[String] = []
var _dt := 1.0 / 60.0
var _b: Node3D
var _young: GuardBrain
var _old: GuardBrain
var _duo: GuardDuo
var _ears := Hearer.new()
var _raid := FakeRaid.new()

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _finish() -> void:
	if _fails.is_empty():
		print("GUARD DUO OK")
		quit(0)
	else:
		for f in _fails:
			printerr("GUARD DUO FAIL: " + f)
		quit(1)

func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

func _run() -> void:
	Depot6Guards.dog_chance_override = 0.0
	Depot6Guards.roll_places = false   # the noises and spots below are round the pair's own beat (random places: guard_places_test)
	_b = (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(_b)
	var t0 := Time.get_ticks_msec()
	while not _b.guards.done and Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		await physics_frame
	var gs: Depot6Guards = _b.guards
	_check(gs.done and gs.guards.size() == 4 and gs.duos.size() == 1, "want 4 guards and 1 pair, have %d and %d" % [gs.guards.size(), gs.duos.size()])
	if not _fails.is_empty():
		_finish()
		return
	_duo = gs.duos[0]
	_young = _duo.young
	_old = _duo.old
	_check(_young.guard.variant == "kapiszon" and _old.guard.variant == "musor", "the pair is %s / %s" % [_young.guard.variant, _old.guard.variant])
	for g in gs.guards:
		g.drive_enabled = false
		var br := g.get_node("Brain") as GuardBrain
		br.set_physics_process(false)
		br.cfg["arrivalGrace"] = 0.0
	_duo.set_physics_process(false)
	_duo.rng.seed = 1105
	root.add_child(_ears)
	_ears.add_to_group(GuardBrain.HEARERS_GROUP)
	root.add_child(_raid)
	_old._raid = _raid
	_young._raid = _raid
	for i in 3:
		await physics_frame
	_lap()
	if _fails.is_empty():
		await _delegation()
		await _reactions(gs)
		await _from_join()
		await _smoke()
		await _cost(gs)
	_finish()

# One step of the pair, in the order the game runs them: bodies, brains, duo.
func _step(players: Array = []) -> void:
	for br: GuardBrain in [_young, _old]:
		br.guard.step(_dt)
		br.guard.model.advance(_dt)
		br.tick(_dt, players)
	_duo.tick(_dt)

func _until(done: Callable, secs: float, players: Array = []) -> float:
	var t := 0.0
	while t < secs:
		_step(players)
		t += _dt
		if done.call():
			return t
	return -1.0

# The old one and the duo; the young one stands where he is and notices nobody.
func _old_only(done: Callable, secs: float, players: Array = []) -> float:
	var t := 0.0
	while t < secs:
		_old.guard.step(_dt)
		_old.guard.model.advance(_dt)
		_old.tick(_dt, players)
		_duo.tick(_dt)
		t += _dt
		if done.call():
			return t
	return -1.0

# ---- 1. a whole lap ------------------------------------------------------------------------------------------

func _lap() -> void:
	var yg := _young.guard
	var og := _old.guard
	var nav: Depot6Nav = _b.nav
	var map := nav.region.get_navigation_map()
	for i in yg.route.size():
		var p: Vector3 = yg.route[i].pos
		var on := NavigationServer3D.map_get_closest_point(map, p)
		_check(_flat(on, p) < 0.6, "route point %d %s is %.1f m off the walkable mesh" % [i, p, _flat(on, p)])
	yg.stuck_count = 0
	og.stuck_count = 0
	yg.visits.clear()
	var gaps: Array[float] = []
	var waits: Array[float] = []
	var wait := 0.0       # seconds of this wait, smoke breaks aside (waitMax is about those)
	var stood := 0.0
	var smokes := 0
	var smoking := false
	var nearest := INF
	var t := 0.0
	while t < 1500.0:
		_step()
		t += _dt
		gaps.append(_flat(yg.global_position, og.global_position))
		if _duo.waiting:
			stood += _dt
			wait += 0.0 if _duo.smoking else _dt
		elif wait > 0.0:
			waits.append(wait)
			wait = 0.0
		if _duo.smoking and not smoking:
			smokes += 1
		smoking = _duo.smoking
		for g in [yg, og]:
			nearest = minf(nearest, Vector2(g.global_position.x, g.global_position.z).distance_to(START))
		var all := true
		for i in yg.route.size():
			all = all and int(yg.visits.get(i, 0)) >= 1
		if all:
			break
	for i in yg.route.size():
		_check(int(yg.visits.get(i, 0)) >= 1, "(1) the young one never reached point %d %s" % [i, yg.route[i].pos])
	_check(yg.stuck_count == 0 and og.stuck_count == 0, "(1) stuck: young %d, old %d" % [yg.stuck_count, og.stuck_count])
	var sorted := gaps.duplicate()
	sorted.sort()
	var longest := 0.0
	for w in waits:
		longest = maxf(longest, w)
	print("GUARD DUO lap: %.0f s, gap min %.1f / median %.1f / 95%% %.1f / max %.1f m, young waited %d times (%.0f s in all, longest %.1f s smoke aside), %d smokes, nearest to your start %.1f m" % [
		t, sorted[0], sorted[sorted.size() / 2], sorted[int(sorted.size() * 0.95)], sorted[sorted.size() - 1], waits.size(), stood, longest, smokes, nearest])
	_check(sorted[sorted.size() - 1] < 12.0, "(1) the old one was left %.1f m behind" % sorted[sorted.size() - 1])
	_check(sorted[sorted.size() / 2] > 3.0 and sorted[sorted.size() / 2] < 8.0, "(1) typical gap %.1f m" % sorted[sorted.size() / 2])
	_check(longest <= 10.0, "(1) he stood %.1f s for the old one, smoke aside" % longest)
	_check(smokes >= 3, "(1) only %d smoke breaks in %.0f s" % [smokes, t])
	_check(nearest > 10.0, "(1) they came %.1f m from your start" % nearest)
	var keys := _ears.said.map(func(s: Array) -> String: return s[1])
	_check("patrol" in keys and "smoke" in keys, "(1) lines heard: %s" % str(keys))

# Both back on a quiet beat at these spots, with nothing remembered.
func _reset(young_at: Vector3, old_at: Vector3) -> void:
	for pair in [[_young, young_at], [_old, old_at]]:
		var br: GuardBrain = pair[0]
		br._cuff = null
		br._end_look()
		br.set_state("patrol")
		br.peace.clear()
		br.bound.clear()
		br.touch.clear()
		br._results.clear()
		br.best = {}
		br.spot = 0.0
		br.hear = 0.0
		br.alert_left = 0.0
		br._stagger_wait = 0.0
		br.guard.velocity = Vector3.ZERO
		br.guard.global_position = pair[1]
		br.guard.rotation.y = PI   # looking toward +Z
		br.guard.stop()
	_young.guard.resume_route(true)
	_duo._end_smoke()
	_duo._delegate_cd = 0.0
	_duo._busy_t = 0.0
	_duo._join_spent = false
	_duo._trailing = false
	_duo.waiting = false
	_duo._walk_on = 0.0
	_duo._calm_left = 0.0
	_duo._smoke_in = 1000.0
	_ears.said.clear()

# ---- 2 + 3. who goes to look ---------------------------------------------------------------------------------

func _delegation() -> void:
	_reset(Vector3(45, 0.05, 22), Vector3(45, 0.05, 30))
	await physics_frame
	var noise := Vector3(45, 0, 40)
	_check(_old.hear_point(noise, 1.0), "(2) the old one did not hear a sprint-loud noise 10 m off")
	_check(_young.state == "check" and _young._check_pos.distance_to(noise) < 0.1, "(2) the young one is %s, not checking the noise" % _young.state)
	_check(_old.state == "suspicious" and _old.guard.get_state() == "hold", "(2) the old one should stand and look, he is %s / %s" % [_old.state, _old.guard.get_state()])
	_check(["D", "send"] in _ears.said and not ["C", "suspicious"] in _ears.said, "(2) lines at the order: %s" % str(_ears.said))
	var answered := _until(func() -> bool: return ["C", "suspicious"] in _ears.said, 1.9)
	_check(answered > 1.0, "(2) the young one answered after %.2f s, want about 1.2" % answered)
	var joined := _until(func() -> bool: return _old.state == "join", 6.0) + answered   # from the order on
	_check(joined >= 1.8 and joined <= 2.3, "(2) the old one joined after %.2f s (want about 2)" % joined)
	_check(["D", "join"] in _ears.said, "(2) no join line: %s" % str(_ears.said))
	_check(_young.guard.walk_speed < _young.guard.check_speed and absf(_young.guard._speed - _young.guard.check_speed) < 0.01, "(2) the young one checks at %.2f m/s" % _young.guard._speed)
	var stood := _until(func() -> bool: return _old.state == "join" and _old.guard.get_state() == "hold", 20.0)
	var short := _flat(_old.guard.global_position, noise)
	_check(stood > 0.0 and short > 3.0 and short < 3.7, "(2) he stopped %.2f m short (want 3.5), state %s" % [short, _old.state])
	var back := _until(func() -> bool: return _old.state != "join", 30.0)
	_check(back > 0.0 and _young.state in ["return", "patrol"], "(2) he did not give up with the young one (%s / %s)" % [_old.state, _young.state])
	_until(func() -> bool: return _old.state == "patrol", 30.0)
	_check(_old.state == "patrol", "(2) he did not go back to trailing (%s)" % _old.state)
	print("GUARD DUO delegation: join after %.2f s, stopped %.2f m short" % [joined, short])
	# Inside the cooldown he only re-aims: no new order, and he still does not go.
	_reset(Vector3(45, 0.05, 22), Vector3(45, 0.05, 30))
	await physics_frame
	_old.hear_point(noise, 1.0)
	_ears.said.clear()
	_old.hear_point(Vector3(45, 0, 36), 1.0)
	_check(_ears.said.is_empty() and _young._check_pos.distance_to(noise) < 0.1 and _old.state == "suspicious" and _old._stim_pos.z == 36.0,
		"(2) second noise in the cooldown: said %s, young to %s, old %s" % [str(_ears.said), _young._check_pos, _old.state])
	# 3. the young one is after somebody else: the old one checks for himself.
	_reset(Vector3(45, 0.05, 22), Vector3(45, 0.05, 30))
	await physics_frame
	_young._last_seen_pos = Vector3(45, 0, 10)
	_young._enter_search()
	_old.hear_point(noise, 1.0)
	_check(_old.state == "check" and not ["D", "send"] in _ears.said, "(3) with the young one searching the old one is %s, said %s" % [_old.state, str(_ears.said)])

# ---- 4. reaction --------------------------------------------------------------------------------------------

func _reactions(gs: Depot6Guards) -> void:
	var took := {}
	for i in [0, 2, 3]:
		var br := gs.guards[i].get_node("Brain") as GuardBrain
		_reset(Vector3(60, 0.05, 48.5), Vector3(70, 0.05, 48.5))
		br.set_state("patrol")
		br.spot = 0.0
		br.guard.global_position = Vector3(45, 0.05, 25)
		br.guard.rotation.y = PI
		br.guard.stop()
		br._sense_acc = 0.0
		br._sway_t = 0.0
		await physics_frame
		var p := _player(Vector3(45, 0, 33))
		var t := 0.0
		while t < 8.0 and br.state != "chase":
			br.tick(_dt, [p])
			t += _dt
		took[br.guard.variant] = t
		p.free()
		br.set_state("patrol")
		br.spot = 0.0
	print("GUARD DUO reaction, lit man 8 m ahead: Kapiszon %.2f s, Kaban %.2f s, Musor %.2f s" % [took["kapiszon"], took["kaban"], took["musor"]])
	_check(took["kapiszon"] < took["kaban"] and took["kaban"] < took["musor"] and took["musor"] < 8.0, "(4) reaction times %s" % str(took))

func _player(pos: Vector3) -> FakePlayer:
	var p := FakePlayer.new()
	p.add_to_group("player")
	root.add_child(p)
	p.global_position = pos
	return p

# ---- 5. out of "join" ---------------------------------------------------------------------------------------

func _start_join(about: Node3D = null) -> void:
	_reset(Vector3(45, 0.05, 22), Vector3(45, 0.05, 30))
	await physics_frame
	_young.send_to_check(Vector3(45, 0, 44), about)
	_check(_until(func() -> bool: return _old.state == "join", 4.0) > 0.0, "(5) no join (%s / %s)" % [_old.state, _young.state])

func _from_join() -> void:
	await _start_join()
	_check(_old.stagger(Vector3(45, 0, 20)) and _old.state == "stagger", "(5) a bottle in join: %s" % _old.state)
	_until(func() -> bool: return _old.state == "search", 6.0)
	_check(_old.state == "search", "(5) after the bottle: %s" % _old.state)
	# A man steps in front of the old one: seen, chased, cuffed.
	await _start_join()
	var p := _player(_old.guard.global_position + Vector3(0, -0.05, 2.0))
	var caught := _old_only(func() -> bool: return _old.state == "caught", 8.0, [p])   # the young one does not see him
	_check(caught > 0.0, "(5) from join he did not catch a man 2 m ahead (%s)" % _old.state)
	_old_only(func() -> bool: return _old.state != "caught", 12.0, [p])
	_check(_raid.calls == 1 and _old.peace.has(p.get_instance_id()) and _young.peace.has(p.get_instance_id()), "(5) after the cuffs: calls %d, %s" % [_raid.calls, _old.state])
	p.free()
	# Peace (another guard cuffed the man this is all about).
	var q := _player(Vector3(45, 0, 90))
	await _start_join(q)
	GuardBrain.grant_peace(self, q, 30.0)
	_check(_old.state == "return" and _young.state == "return", "(5) peace in join: old %s, young %s" % [_old.state, _young.state])
	q.free()
	# The young one chases: the old one runs after him and stops at cuffing range.
	var r := _player(Vector3(45, 0, 90))
	await _start_join()
	_young._enter_chase(r)
	_young.set_state("chase")
	var at := Vector3(45, 0, 38)
	var ran := false
	var t := 0.0
	var stopped := -1.0
	while t < 6.0:
		_young._last_seen_pos = at
		_old_only(func() -> bool: return true, _dt)
		t += _dt
		ran = ran or (_old.guard.model.get_state() == "run" and absf(_old.guard._speed - _old.guard.run_speed * 0.75) < 0.01)
		if ran and _old.guard.get_state() == "hold":
			stopped = _flat(_old.guard.global_position, at)
			break
	_check(ran and stopped > 2.3 and stopped < 3.2, "(5) hot join: ran %s, stopped %.2f m from where he was last seen (want 3)" % [ran, stopped])
	_check(["C", "chase"] in _ears.said, "(5) no chase line: %s" % str(_ears.said))
	r.free()
	# joinMax: the young one's check never ends (he is not stepped).
	await _start_join()
	var gave := _old_only(func() -> bool: return _old.state != "join", 40.0)
	_check(gave > 23.0 and gave < 26.0, "(5) joinMax: gave up after %.1f s" % gave)
	_old_only(func() -> bool: return _old.state == "join", 10.0)
	_check(_old.state != "join", "(5) he joined the same check again")
	print("GUARD DUO from join: caught after %.1f s, hot join stopped %.2f m short, joinMax after %.1f s" % [caught, stopped, gave])

# ---- 6. smoke ------------------------------------------------------------------------------------------------

func _smoke() -> void:
	_reset(Vector3(45, 0.05, 22), Vector3(45, 0.05, 30))
	await physics_frame
	_duo._smoke_in = 0.5
	_check(_until(func() -> bool: return _duo.smoking, 2.0) > 0.0, "(6) no smoke when due")
	var pose := "smoke" if GuardPose.STATE_WEIGHTS.has("smoke") else "idle"
	_check(_old.view_scale < 0.4 and _old.guard.model.get_state() == pose and ["D", "smoke"] in _ears.said, "(6) smoking: view x%.2f, pose %s" % [_old.view_scale, _old.guard.model.get_state()])
	var lasted := _until(func() -> bool: return not _duo.smoking, 20.0)
	_check(lasted > 11.5 and lasted < 12.5 and _old.view_scale == 1.0, "(6) the break lasted %.1f s" % lasted)
	_duo.start_smoke()
	_old.hear_point(Vector3(45, 0, 40), 1.0)
	_step()
	_check(not _duo.smoking and _old.view_scale == 1.0 and _old.state != "patrol", "(6) a loud noise did not end the smoke (%s)" % _old.state)
	_reset(Vector3(45, 0.05, 22), Vector3(45, 0.05, 30))
	await physics_frame
	_duo._calm_left = 45.0
	_duo._smoke_in = 0.0
	_until(func() -> bool: return _duo.smoking, 3.0)
	_check(not _duo.smoking, "(6) a cigarette within 45 s of a chase")

# ---- cost ------------------------------------------------------------------------------------------------------

# Every brain on its beat with one man standing in the yard: the cost of one tick (not a test, a number for the report).
func _cost(gs: Depot6Guards) -> void:
	_reset(Vector3(45, 0.05, 22), Vector3(45, 0.05, 30))
	await physics_frame
	var p := _player(Vector3(31.5, 0, 33))
	p.stealth_visibility = 0.05
	var brains: Array = gs.guards.map(func(g: GuardPatrol) -> GuardBrain: return g.get_node("Brain"))
	for br: GuardBrain in brains:
		br.tick_usec = 0
		br.tick_count = 0
		br._sense_acc = 0.0
	var duo_us := 0
	for i in 1800:
		for br: GuardBrain in brains:
			br.guard.step(_dt)
			br.tick(_dt, [p])
		var t0 := Time.get_ticks_usec()
		_duo.tick(_dt)
		duo_us += Time.get_ticks_usec() - t0
	var us: Array = brains.map(func(br: GuardBrain) -> float: return float(br.tick_usec) / br.tick_count)
	print("GUARD DUO cost per tick, us: A %.1f, B %.1f, C %.1f, D %.1f (two guards %.1f in all, four %.1f); duo %.1f" % [
		us[0], us[1], us[2], us[3], us[0] + us[1], us[0] + us[1] + us[2] + us[3], duo_us / 1800.0])
	p.free()
