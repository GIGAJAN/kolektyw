# Headless test of the bottle on the head (#758: scripts/thrown_bottle.gd, GuardBrain.stagger, the "stagger" pose).
#   godot --headless --path godot -s res://test/stagger_test.gd --fixed-fps 60
# The guard runs himself (real physics and brain), bottles fly for real. (1) head: stagger for `seconds`, blind, deaf and harmless,
# hand to his head; then running to where the thrower stood, jumpy; (2) chest, 0.5 m beside the head, through a wall, a stone to
# the head: no stagger; (3) not again before `againAfter`; (4) in a chase: stagger, then search; (5) not while cuffing or just arrived.
# Prints "STAGGER OK" (exit 0) or "STAGGER FAIL: <reasons>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")

class Man extends CharacterBody3D:   # the thrower, with the numbers the real player feeds the guards
	var stealth_visibility := 0.0
	var stealth_noise := 0.0
	var stealth_light := 0.0
	var stealth_move := "still"
	func show_(lit: float, loud := 0.0) -> void:
		stealth_visibility = lit
		stealth_light = lit
		stealth_noise = loud

var _fails: PackedStringArray = []
var _root: Node3D
var _man: Man
var _guard: GuardPatrol
var _brain: GuardBrain
var _wall: StaticBody3D
var _cfg: Dictionary

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _frames(n: int) -> void:
	for i in n:
		await physics_frame
		await process_frame

func _secs(s: float) -> void:
	await _frames(int(round(s * 60.0)))

func _box(pos: Vector3, size: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	b.add_child(cs)
	b.position = pos
	_root.add_child(b)
	return b

func _build() -> void:
	_root = Node3D.new()
	root.add_child(_root)
	_box(Vector3(0, -0.5, 0), Vector3(120, 1, 120))
	_wall = _box(Vector3(200, 1.5, 0), Vector3(3, 3, 0.1))   # parked away
	var nm := NavigationMesh.new()
	nm.vertices = PackedVector3Array([Vector3(-55, 0, -55), Vector3(55, 0, -55), Vector3(55, 0, 55), Vector3(-55, 0, 55)])
	nm.add_polygon(PackedInt32Array([0, 1, 2, 3]))
	var region := NavigationRegion3D.new()
	region.navigation_mesh = nm
	_root.add_child(region)
	_man = Man.new()
	_man.add_to_group("player")
	_man.add_child(Camera3D.new())
	_root.add_child(_man)
	var map := _root.get_world_3d().navigation_map
	var n := 0
	while (NavigationServer3D.map_get_iteration_id(map) == 0 or NavigationServer3D.map_get_closest_point(map, Vector3(4, 0, 4)).distance_to(Vector3(4, 0, 4)) > 1.0) and n < 600:
		await physics_frame
		n += 1

# A fresh guard standing at the origin, looking toward -Z; the thrower behind him and aside, in the dark.
func _new_guard() -> void:
	if _guard != null:
		_guard.queue_free()
		await _frames(2)
	_man.global_position = Vector3(6, 0, 6)
	_man.show_(0.0)
	var def := {"id": "T", "variant": "suchar", "speed": 1.6, "runSpeed": 3.05, "start": 0,
		"route": [{"x": 0, "z": 0, "pause_s": 1000.0, "look_yaw": 0}]}
	_guard = GuardPatrol.create(def, GameData.load_data("depot6/guards")["tuning"], true)
	_root.add_child(_guard)
	_brain = GuardBrain.attach(_guard)
	_brain.cfg["arrivalGrace"] = 0.0
	await _secs(1.0)

# A thrown thing from `from` straight to `to` (no hand). Waits until it lands; returns it.
func _fly(what: String, from: Vector3, to: Vector3, secs := 0.3) -> ThrownStone:
	var s := Throwing.launch(_man.get_child(0), [_man.get_rid()], 0.5, 0.0, what)
	s.velocity = (to - from) / secs + Vector3.UP * float(Throwing.spec(what)["gravity"]) * secs * 0.5
	_root.add_child(s)
	s.global_position = from
	for i in 240:
		await physics_frame
		if not is_instance_valid(s) or s.has_landed:
			break
	return s

# At his head (or `off` from it) from 3 m in front of him.
func _at_head(what := "bottle", off := Vector3.ZERO) -> ThrownStone:
	var head := _guard.eye_position() + off
	return await _fly(what, head + _guard.forward() * 3.0 + Vector3(0, 0.1, 0), head)

# Seconds (counted in physics frames) until the guard leaves "stagger".
func _rest_of_stagger() -> float:
	var n := 0
	while _brain.state == "stagger" and n < 600:
		await _frames(1)
		n += 1
	return n / 60.0

func _run() -> void:
	await process_frame
	await _build()
	_cfg = GameData.load_data("guard_brain")["stagger"]
	_check(String(Throwing.spec("bottle")["effect"]) == "stagger" and String(Throwing.spec("stone")["effect"]) != "stagger", "only the bottle should have the stagger effect")
	await _head()
	await _not_head()
	await _again()
	await _chase()
	await _cannot()
	DirAccess.remove_absolute("user://save.json")
	print("STAGGER OK" if _fails.is_empty() else "STAGGER FAIL: %s" % "; ".join(_fails))
	quit(0 if _fails.is_empty() else 1)

func _head() -> void:
	# the control: without a bottle this lit man in front of him is chased
	await _new_guard()
	_man.global_position = Vector3(0, 0, -3)
	_man.show_(0.9)
	await _secs(3.0)
	_check(_brain.state in ["chase", "caught"], "(1) control: a lit man 3 m ahead should be chased (%s)" % _brain.state)

	await _new_guard()
	var spot := _man.global_position
	await _at_head()
	_check(_brain.state == "stagger" and _guard.model.get_state() == "stagger", "(1) a head hit should stagger him (%s / %s)" % [_brain.state, _guard.model.get_state()])
	var from := _guard.global_position
	_man.global_position = from + _guard.forward() * 3.0   # in front of him, lit and loud
	_man.show_(0.95, 1.0)
	await _secs(1.0)
	_check(_brain.state == "stagger" and _brain.spot == 0.0 and _brain.hear == 0.0, "(1) staggered, he should not notice a lit man ahead (%s, see %.2f hear %.2f)" % [_brain.state, _brain.spot, _brain.hear])
	_check(not _brain.hear_point(from + Vector3(2, 0, 0), 1.0), "(1) staggered, he should not hear a noise")
	var parts: Dictionary = _guard.model._parts
	var v: Dictionary = _guard.model._v
	var gap := (parts.handR as Node3D).global_position.distance_to((parts.head as Node3D).global_position)
	_check(gap < float(v.headR) + 0.15 and not (parts.baton as Node3D).visible, "(1) his right hand should be at his head (%.2f m from its centre)" % gap)
	_man.global_position = from + _guard.forward() * 0.8   # within his reach
	await _secs(1.0)
	_check(_brain.state == "stagger" and _brain.caught_count == 0, "(1) staggered, he should not catch at 0.8 m (%s)" % _brain.state)
	var moved := _guard.global_position.distance_to(from)
	_check(moved < 0.1, "(1) he should stand where he is (moved %.2f m)" % moved)
	_man.global_position = Vector3(30, 0, -30)   # gone before he comes round
	_man.show_(0.0)
	var lasted := 2.0 + await _rest_of_stagger()
	_check(absf(lasted - float(_cfg["seconds"])) < 0.2, "(1) the stagger lasted %.2f s, data says %.1f" % [lasted, float(_cfg["seconds"])])
	_check(_brain.state == "search" and _guard.get_state() == "goto" and _guard.model.get_state() == "run", "(1) then he should run to search (%s / %s / %s)" % [_brain.state, _guard.get_state(), _guard.model.get_state()])
	_check(_brain._last_seen_pos.distance_to(spot) < 0.1, "(1) he should head for where the thrower stood (%s, was %s)" % [_brain._last_seen_pos, spot])
	_check(_brain.alert_left > float(_brain.cfg["alertSeconds"]) - 0.2, "(1) he should be jumpy (alert_left %.1f)" % _brain.alert_left)
	await _secs(1.0)
	var speed := Vector2(_guard.velocity.x, _guard.velocity.z).length()
	await _secs(3.0)
	var off := Vector2(_guard.global_position.x - spot.x, _guard.global_position.z - spot.z).length()
	_check(speed > 2.5 and off < 1.0, "(1) running there: %.2f m/s, %.2f m from the thrower's spot" % [speed, off])
	print("head: staggered %.2f s, hand %.2f m from the head centre, then ran at %.2f m/s to %.2f m from the thrower's spot" % [lasted, gap, speed, off])
	# low in the face, where the broad chest ball reaches too
	await _new_guard()
	await _at_head("bottle", Vector3(0, -0.12, 0))
	_check(_brain.state == "stagger", "(1) a bottle on the chin is a head hit (%s)" % _brain.state)

func _not_head() -> void:
	await _new_guard()
	var chest := _guard.global_position + Vector3.UP * float(Throwing.spec("bottle")["bodyChest"])
	var hit := await _fly("bottle", chest + _guard.forward() * 3.0, chest)
	var near := hit.land_pos.distance_to(chest)
	_check(_brain.state == "check" and near <= float(Throwing.spec("bottle")["bodyRadius"]) + 0.01, "(2) chest: it should smash there and only be heard (%s, %.2f m off)" % [_brain.state, near])
	print("chest: smashed %.2f m from its centre -> %s" % [near, _brain.state])
	for side: float in [0.5, -0.5]:
		await _new_guard()
		var miss := await _at_head("bottle", Vector3(side, 0, 0))
		var past := (miss.land_pos - _guard.global_position).dot(-_guard.forward())
		_check(_brain.state != "stagger" and _brain._stagger_wait == 0.0 and miss.land_pos.y < 0.2 and past > 0.5, "(2) %.1f m beside the head: it should fly on (%s, %s)" % [side, _brain.state, miss.land_pos])
	await _new_guard()
	_wall.position = Vector3(0, 1.5, -0.6)
	await _frames(3)
	var walled := await _at_head()
	_check(_brain.state != "stagger" and _brain._stagger_wait == 0.0 and walled.land_pos.z < -0.5, "(2) a wall should take the bottle (%s, %s)" % [_brain.state, walled.land_pos])
	_wall.position = Vector3(200, 1.5, 0)
	await _frames(3)
	await _new_guard()
	await _at_head("stone")
	_check(_brain.state != "stagger" and _brain._stagger_wait == 0.0, "(2) a stone to the head should not stagger him (%s)" % _brain.state)
	print("0.5 m beside, through a wall, a stone: no stagger")

func _again() -> void:
	await _new_guard()
	var spot := _man.global_position
	await _at_head()
	_check(_brain.state == "stagger", "(3) first bottle")
	await _secs(3.0)
	_man.global_position = Vector3(30, 0, -30)   # the second one is thrown from somewhere else
	var head := _guard.eye_position() + _guard.velocity * 0.12
	var second := await _fly("bottle", head + _guard.forward() * 1.5, head, 0.12)
	await _frames(2)
	_check(second.has_landed and second.land_pos.y > 1.0, "(3) the second bottle should break on his head (%s)" % second.land_pos)
	_check(_brain.state == "search" and _brain._last_seen_pos.distance_to(spot) < 0.1 and _guard.get_state() == "goto",
		"(3) a second bottle 3 s later: no stagger, still searching at the first throw spot (%s, %s)" % [_brain.state, _brain._last_seen_pos])
	var state := _brain.state
	var near := _guard.global_position + Vector3(-5, 0, 0)
	await _fly("bottle", near + Vector3(0, 1.6, 1), near)
	_check(_brain.state == "check" and _brain._check_pos.distance_to(near) < 0.3,
		"(3) a bottle landing 5 m away should be a normal noise (%s, %s)" % [_brain.state, _brain._check_pos])
	print("again: second head bottle -> %s, a bottle 5 m away -> %s" % [state, _brain.state])
	await _secs(float(_cfg["againAfter"]) - 3.0)
	_guard.drive_enabled = false   # hold him still to aim at
	await _secs(1.0)
	await _at_head()
	_check(_brain.state == "stagger", "(3) after againAfter a bottle should stagger him again (%s)" % _brain.state)
	print("after %.0f s -> %s" % [float(_cfg["againAfter"]), _brain.state])
	# only the man it breaks on ignores it: his mate 6 m off comes to look
	await _new_guard()
	await _at_head()
	var mate := GuardPatrol.create({"id": "M", "variant": "suchar", "start": 0, "route": [{"x": -6, "z": 0, "pause_s": 1000.0, "look_yaw": 0}]},
		GameData.load_data("depot6/guards")["tuning"], true)
	_root.add_child(mate)
	var other := GuardBrain.attach(mate)
	other.cfg["arrivalGrace"] = 0.0
	await _secs(3.0)
	_guard.drive_enabled = false
	_check(other.state == "patrol", "(3) the mate should be on patrol (%s)" % other.state)
	await _at_head()
	_check(_brain.state == "search" and other.state == "check", "(3) he ignores it, his mate hears it (%s / %s)" % [_brain.state, other.state])
	mate.queue_free()
	await _frames(2)

func _chase() -> void:
	await _new_guard()
	_man.global_position = Vector3(0, 0, -10)
	_man.show_(0.9)
	for i in 300:
		await _frames(1)
		if _brain.state == "chase":
			break
	_check(_brain.state == "chase", "(4) no chase to interrupt (%s)" % _brain.state)
	await _secs(0.5)
	var spot := _man.global_position
	var head := _guard.eye_position()
	await _fly("bottle", head + _guard.forward() * 1.5, head, 0.12)
	_check(_brain.state == "stagger", "(4) a hit during a chase should stagger him (%s)" % _brain.state)
	_man.global_position = Vector3(30, 0, 30)
	_man.show_(0.0)
	var lasted := await _rest_of_stagger()
	_check(_brain.state == "search" and _brain._last_seen_pos.distance_to(spot) < 0.1 and _brain.caught_count == 0, "(4) then search at the thrower's spot (%s)" % _brain.state)
	print("in a chase: staggered %.2f s -> %s" % [lasted, _brain.state])

func _cannot() -> void:
	await _new_guard()
	_brain.cfg["arrivalGrace"] = 1000.0
	_check(not _brain.stagger(Vector3.ZERO) and _brain.state == "patrol", "(5) not just after he arrived")
	_brain.cfg["arrivalGrace"] = 0.0
	_man.global_position = Vector3(0, 0, -2)
	_man.show_(0.9)
	for i in 600:
		await _frames(1)
		if _brain.state == "caught":
			break
	_check(_brain.state == "caught", "(5) he should have caught the man (%s)" % _brain.state)
	_check(not _brain.stagger(Vector3.ZERO) and _brain.state == "caught", "(5) not while he is cuffing")
