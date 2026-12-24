# Headless test of the end of the stare (#1092, scripts/npc/guard_brain.gd): something only half noticed gets a short look, then
# he walks over; no state between "nothing" and "seen" lasts for ever.
#   godot --headless --path godot -s res://test/guard_stare_test.gd
# The small world of guard_touch_test.gd (a floor, a flat walkable mesh), stepped by hand. The fake player is a Node3D with the
# stealth_* numbers. Cases: (1) a dark still shape 3 m ahead: walks over after checkAfter, finds him; (2) he slips away unseen
# as the guard starts: walk to the spot, look round, back to patrol, eyes and torch on the spot meanwhile; (3) a short glimpse:
# shrugs, no walk; (4) a shape that comes and goes: walks over by suspiciousMaxSeconds; (5) a sound only half heard that goes
# on: walks over; (6) a shape he can never reach, 120 s: no state past its cap; (7) plainly seen: chase as fast as ever, no
# walk in between; a dark man at 8 m: nothing; (8) a cuffed man half seen: he looks, never walks over.
# Prints "GUARD STARE OK" (exit 0) or "GUARD STARE FAIL: <reason>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")

class FakePlayer extends Node3D:
	var stealth_visibility := 0.0
	var stealth_noise := 0.0
	var stealth_light := 0.0
	var stealth_move := "still"
	var cuffs: RefCounted

class Shackles extends RefCounted:
	var cuffed := true

const HALF := 0.04    # visibility of a crouched man in the dark: at 3 m about 0.6 of what the eye needs
const AT := Vector3(0.0, 0.0, -3.0)

var _fails: Array[String] = []
var _root: Node3D
var _guard: GuardPatrol
var _brain: GuardBrain
var _cfg: Dictionary
var _seen: Array = []      # [time, state]
var _t := 0.0
var _dt := 1.0 / 60.0
var _longest := {}
var _since := 0.0

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _run() -> void:
	_cfg = GameData.load_data("guard_brain")["BRAIN"]
	_check(float(_cfg["checkAfter"]) > 0.5 and float(_cfg["checkAfter"]) < float(_cfg["suspiciousFor"]),
		"checkAfter must be a short look, less than suspiciousFor")
	await _build_world()
	await _case_walks_over()
	await _case_slips_away()
	await _case_glimpse()
	await _case_flicker()
	await _case_half_heard()
	await _case_never_reached()
	await _case_plain()
	await _case_cuffed()
	if _fails.is_empty():
		print("GUARD STARE OK")
		quit(0)
	else:
		for f in _fails:
			printerr("GUARD STARE FAIL: " + f)
		quit(1)

func _build_world() -> void:
	_root = Node3D.new()
	root.add_child(_root)
	var floor_body := StaticBody3D.new()
	var s := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(100, 1, 100)
	s.shape = b
	floor_body.add_child(s)
	floor_body.position = Vector3(0, -0.5, 0)
	_root.add_child(floor_body)
	var nm := NavigationMesh.new()
	nm.vertices = PackedVector3Array([Vector3(-45, 0, -45), Vector3(45, 0, -45), Vector3(45, 0, 45), Vector3(-45, 0, 45)])
	nm.add_polygon(PackedInt32Array([0, 1, 2, 3]))
	var region := NavigationRegion3D.new()
	region.navigation_mesh = nm
	_root.add_child(region)
	for i in 3:
		await physics_frame
	var map := _root.get_world_3d().navigation_map
	var n := 0
	while NavigationServer3D.map_get_iteration_id(map) == 0 and n < 120:
		await physics_frame
		n += 1

# A guard on a one-point beat at the origin facing -Z, torch off (the dark is the point).
func _new_guard() -> void:
	if _guard != null:
		_guard.queue_free()
		await physics_frame
	var cfg := GameData.load_data("depot6/guards")
	_guard = GuardPatrol.create({"id": "T", "variant": "suchar", "speed": 1.6, "runSpeed": 5.4, "start": 0,
		"route": [{"x": 0, "z": 0, "pause_s": 1000.0, "look_yaw": 0}]}, cfg["tuning"], false)
	_root.add_child(_guard)
	_guard.drive_enabled = false
	_brain = GuardBrain.attach(_guard)
	_brain.set_physics_process(false)
	_brain.cfg["arrivalGrace"] = 0.0
	for i in 3:
		await physics_frame
	for i in 30:
		_step([])
	_t = 0.0
	_since = 0.0
	_longest = {}
	_seen = []
	_brain.state_changed.connect(func(old: String, to: String):
		_longest[old] = maxf(float(_longest.get(old, 0.0)), _t - _since)
		_since = _t
		_seen.append([_t, to]))

func _player(at: Vector3, vis: float) -> FakePlayer:
	var p := FakePlayer.new()
	p.stealth_visibility = vis
	p.stealth_light = vis
	_root.add_child(p)
	p.global_position = at
	return p

func _step(players: Array) -> void:
	_t += _dt
	_guard.step(_dt)
	_guard.model.advance(_dt)
	_brain.tick(_dt, players)

# Steps until the guard enters `state` (true) or `secs` pass.
func _until(players: Array, state: String, secs: float) -> bool:
	var end := _t + secs
	while _t < end:
		if _brain.state == state:
			return true
		_step(players)
	return false

func _states() -> Array:
	return _seen.map(func(e): return e[1])

func _when(state: String) -> float:
	for e in _seen:
		if e[1] == state:
			return e[0]
	return -1.0

func _line(name_: String) -> void:
	print("GUARD STARE %s: %s" % [name_, " | ".join(_seen.map(func(e): return "%.1f %s" % [e[0], e[1]]))])

# ---- the cases ------------------------------------------------------------------------------------------------

func _case_walks_over() -> void:
	await _new_guard()
	var p := _player(AT, HALF)
	_check(_until([p], "caught", 20.0), "(1) a half-seen still man 3 m ahead was never found (%s)" % str(_states()))
	var look := _when("check") - _when("suspicious")
	_check(_states().slice(0, 3) == ["suspicious", "check", "chase"], "(1) states %s" % str(_states()))
	_check(absf(look - float(_cfg["checkAfter"])) <= 0.15, "(1) he looked %.2f s, not checkAfter" % look)
	_line("walks over (3 m, dark, still)")
	p.queue_free()
	await physics_frame

func _case_slips_away() -> void:
	await _new_guard()
	var p := _player(AT, HALF)
	_check(_until([p], "check", 10.0), "(2) no walk over (%s)" % str(_states()))
	p.global_position = Vector3(30, 0, 30)
	for i in 30:
		_step([p])
	var look: Variant = _guard.model.look_target()
	_check(look != null and Vector2(look.x - AT.x, look.z - AT.z).length() < 0.1, "(2) his eyes and torch are not on the spot while he walks (%s)" % str(look))
	var near := 99.0
	var end := _t + 30.0
	while _t < end and _brain.state != "patrol":
		_step([p])
		near = minf(near, Vector2(_guard.global_position.x - AT.x, _guard.global_position.z - AT.z).length())
	_check(_states() == ["suspicious", "check", "return", "patrol"], "(2) states %s" % str(_states()))
	_check(near < 0.8, "(2) he did not go to the spot (nearest %.2f m)" % near)
	_check(_guard.model.look_target() == null, "(2) still looking at the spot after giving up")
	_line("slips away unseen")
	p.queue_free()
	await physics_frame

func _case_glimpse() -> void:
	await _new_guard()
	var p := _player(AT, HALF)
	for i in roundi(1.0 / _dt):
		_step([p])
	p.stealth_visibility = 0.0
	p.stealth_light = 0.0
	_check(_until([p], "patrol", 20.0) and not _states().has("check"), "(3) a 1 s glimpse: %s" % str(_states()))
	_line("1 s glimpse")
	p.queue_free()
	await physics_frame

func _case_flicker() -> void:
	await _new_guard()
	var p := _player(AT, HALF)
	var end := _t + 20.0
	while _t < end and _brain.state != "check":
		var on := fmod(_t, 3.0) < 0.2
		p.stealth_visibility = HALF if on else 0.0
		p.stealth_light = p.stealth_visibility
		_step([p])
	var took := _when("check") - _when("suspicious")
	_check(took > 0.0 and took <= float(_cfg["suspiciousMaxSeconds"]) + 0.1, "(4) a shape that comes and goes held him %.1f s (%s)" % [took, str(_states())])
	_line("comes and goes")
	p.queue_free()
	await physics_frame

func _case_half_heard() -> void:
	await _new_guard()
	var p := _player(Vector3(0, 0, 8.0), 0.0)   # behind him
	p.stealth_noise = 0.22                       # at 8 m about 0.8 of what he needs to hear
	_check(_until([p], "check", 10.0), "(5) a half-heard sound that goes on: %s" % str(_states()))
	var look := _when("check") - _when("suspicious")
	_check(absf(look - float(_cfg["checkAfter"])) <= 0.15, "(5) he listened %.2f s, not checkAfter" % look)
	_line("half heard")
	p.queue_free()
	await physics_frame

# The shape stays 3 m ahead of him whatever he does: the worst case, never reached and never gone.
func _case_never_reached() -> void:
	await _new_guard()
	var p := _player(AT, HALF)
	var end := _t + 120.0
	while _t < end:
		p.global_position = _guard.global_position - _guard.global_basis.z * 3.0
		_step([p])
	_longest[_brain.state] = maxf(float(_longest.get(_brain.state, 0.0)), _t - _since)
	var caps := {"suspicious": float(_cfg["suspiciousMaxSeconds"]), "check": float(_cfg["checkMaxSeconds"]) + float(_cfg["checkLookSeconds"]),
		"return": float(_cfg["returnMaxSeconds"])}
	for s in caps:
		_check(float(_longest.get(s, 0.0)) <= float(caps[s]) + 0.2, "(6) %s lasted %.1f s, cap %.1f" % [s, _longest.get(s, 0.0), caps[s]])
	_check(_states().count("check") >= 2 and not _states().has("chase"), "(6) states %s" % str(_states()))
	print("GUARD STARE never reached, 120 s: %d state changes, longest %s" % [_seen.size(), str(_longest)])
	p.queue_free()
	await physics_frame

func _case_plain() -> void:
	await _new_guard()
	var p := _player(Vector3(0, 0, -8.0), 0.6)
	_check(_until([p], "chase", 5.0), "(7) a lit man 8 m ahead: %s" % str(_states()))
	_check(_states() == ["suspicious", "chase"] and _when("chase") <= float(_cfg["reactionDelay"]) + 0.2,
		"(7) a lit man 8 m ahead must be chased after reactionDelay, straight from the look (%s at %.2f s)" % [str(_states()), _when("chase")])
	_line("lit, 8 m")
	p.queue_free()
	await _new_guard()
	p = _player(Vector3(0, 0, -8.0), HALF)
	_check(not _until([p], "suspicious", 10.0), "(7) a dark man 8 m ahead was noticed")
	p.queue_free()
	await physics_frame

func _case_cuffed() -> void:
	await _new_guard()
	var p := _player(AT, HALF)
	p.cuffs = Shackles.new()
	_check(_until([p], "suspicious", 2.0), "(8) he did not look at the cuffed man")
	_check(_until([p], "patrol", 20.0) and not _states().has("check"), "(8) a cuffed man half seen: %s" % str(_states()))
	_line("cuffed")
	p.queue_free()
	await physics_frame
