# Headless test of the footbridge over the tracks of depot 6 (#724; data levels.json "kladka", "stKladkaS", "stKladkaN").
#   godot --headless --path godot -s res://test/depot6_footbridge_test.gd --fixed-fps 60
# Checks: it stands where the plan (buildings.json BRIDGE) has it; no post near a track; every wire passes under it and the live one
# stays away; its floor is steel; the player walks platform -> gate side and back and cannot jump the railing; no patrol leg uses
# it, but a guard who runs after somebody on it gets up there. Prints "DEPOT6 FOOTBRIDGE OK" or "DEPOT6 FOOTBRIDGE FAIL: <reason>".
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const DECK := 7.2
const OFF_TRACK := 3.1   # m from the middle of a track to a post (#724)

var _fails: Array[String] = []
var _b: Node3D
var _player: CharacterBody3D
var _space: PhysicsDirectSpaceState3D

func _initialize() -> void:
	load("res://scripts/depot6/depot6_guards.gd").set("roll_places", false)  # the guards on their own beats (#1117)
	DirAccess.remove_absolute("user://save.json")
	_run()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _frames(n: int) -> void:
	for i in n:
		await physics_frame

func _run() -> void:
	_b = (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(_b)
	await _frames(3)
	_player = get_first_node_in_group("player") as CharacterBody3D
	_space = root.get_world_3d().direct_space_state
	_plan()
	_wires()
	_floor()
	while not _b.nav.ready_ok:
		await physics_frame
	_patrols()
	await _chase()
	for g in _b.find_children("*", "GuardPatrol", true, false):
		g.queue_free()  # nobody comes to look while we walk
	await _frames(2)
	await _walk_over()
	await _railing()
	for f in _fails:
		print("DEPOT6 FOOTBRIDGE FAIL: " + f)
	if _fails.is_empty():
		print("DEPOT6 FOOTBRIDGE OK")
	quit(0 if _fails.is_empty() else 1)

func _entry(list: String, id: String) -> Dictionary:
	for e: Dictionary in GameData.load_data("depot6/levels")[list]:
		if e.get("id") == id:
			return e
	_check(false, "levels.json has no %s" % id)
	return {}

func _plan() -> void:
	var plan: Dictionary = GameData.load_data("depot6/buildings")["BRIDGE"]
	var deck := _entry("ELEVATED", "kladka")
	_check(Depot6Levels.rect(deck["rect"]) == Depot6Levels.rect(plan["deck"]), "the deck is not where the plan has it")
	for s: Dictionary in plan["stairs"]:
		var ours := _entry("STAIRS_UP", {"stairsN": "stKladkaN", "stairsS": "stKladkaS"}[s["id"]])
		_check(Depot6Levels.rect(ours["rect"]) == Depot6Levels.rect(s["rect"]), "%s are not where the plan has them" % s["id"])
	for z: float in deck["postsAt"]:
		for x: float in [30.7, 32.3]:
			for tr: Dictionary in GameData.load_data("depot6/tracks")["TRACKS"]:
				var tz := Depot6Catenary.track_z(tr["id"], x)
				_check(is_nan(tz) or absf(tz - z) >= OFF_TRACK, "a post at z %.1f stands %.2f m from track %s" % [z, absf(tz - z), tr["id"]])

# Wires: under the lowest steel of the bridge wherever they cross it. The live one: never near anybody on the bridge.
func _wires() -> void:
	var low := DECK - float(_entry("ELEVATED", "kladka")["girder"]["down"])
	var crossed := 0
	for s in Depot6Catenary.wire_segments():
		var a: Vector3 = s["a"]
		var b: Vector3 = s["b"]
		for x: float in [30.6, 31.5, 32.4]:
			if x >= minf(a.x, b.x) and x <= maxf(a.x, b.x) and absf(a.x - b.x) > 0.001:
				var y := lerpf(a.y, b.y, (x - a.x) / (b.x - a.x))
				crossed += 1
				_check(y < low - 0.1, "%s %s passes at %.2f m, the steel starts at %.2f" % [s["line"], s["wire"], y, low])
	_check(crossed >= 12, "only %d wire crossings under the bridge" % crossed)
	var warn := float(GameData.load_data("health")["WIRE"]["warnM"])
	var edge := float(GameData.load_data("health")["WIRE"]["edgeM"])
	var nearest := INF
	var live: Node3D = _b.get_node("LiveWire")
	for i in 57:
		var p := Vector3(30.6, DECK, -7.0 + 0.5 * i)
		var n: Dictionary = live.nearest(p)
		nearest = minf(nearest, float(n["flat"]))
	_check(nearest > edge + 0.5, "the live wire comes within %.2f m of the deck" % nearest)
	print("footbridge: live wire %.2f m from the deck (warns %.1f, arcs %.1f)" % [nearest, warn, edge])

func _floor() -> void:
	for p: Vector3 in [Vector3(31.5, DECK, 7.0), Vector3(26.6, 3.98, -6.1), Vector3(36.9, 3.6, 20.1)]:
		var hit := _space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP, p + Vector3.DOWN, 1))
		_check(not hit.is_empty(), "no floor at %s" % p)
		if not hit.is_empty():
			_check(absf(hit["position"].y - p.y) < 0.1, "floor at %s is %.2f high" % [p, hit["position"].y])
			_check(String((hit["collider"] as Node).get_meta("surface", "")) == "metal", "the floor at %s does not sound like metal" % p)

# On his beat no guard goes over the bridge (decided in #724: only when he is after somebody), nor hops onto the platform. Every place
# he can draw (#1117), every leg of it.
func _patrols() -> void:
	var cfg := GameData.load_data("depot6/guards")
	for g: Dictionary in (cfg["guards"] as Array) + (cfg["pois"] as Array):
		var r: Array = g["route"]
		for i in r.size():
			var a: Dictionary = r[i]
			var b: Dictionary = r[(i + 1) % r.size()]
			var top := -INF
			for p in _b.nav.path(Vector3(a["x"], 0, a["z"]), Vector3(b["x"], 0, b["z"])):
				top = maxf(top, p.y)
			_check(top < 0.6, "%s: a guard is %.1f m up on his beat, leg %d" % [g["id"], top, i])

func _chase() -> void:
	var guard: GuardPatrol = _b.find_children("*", "GuardPatrol", true, false)[0]
	var brain := guard.get_node_or_null("Brain")
	for from: Vector3 in [Vector3(43.5, 0.1, 20.1), Vector3(21.0, 0.86, -6.1)]:
		if brain != null:
			brain.process_mode = Node.PROCESS_MODE_DISABLED
		guard.stop()
		await _frames(90)  # he slides to a halt
		guard.global_position = from
		await _frames(5)
		guard.go_to(Vector3(31.5, DECK, 7.0 + from.x * 0.01), true)  # never the same point twice: the agent would keep its old path
		var n := 0
		while n < 1200 and guard.global_position.distance_to(Vector3(31.5, DECK, 7.0)) > 1.0:
			await physics_frame
			n += 1
		_check(n < 1200, "a guard running from %s after somebody on the bridge got to %s" % [from, guard.global_position])
		print("footbridge: a guard ran up from %s in %.1f s" % [from, n / 60.0])

	# Links over the platform's edge: a guard next to it hops up instead of going round by the bridge, and steps down again.
	for x: float in [-30.0, 0.0, 30.0]:
		for q: Array in [[Vector3(x, 0, 2.0), Vector3(x, 0.76, -3.0)], [Vector3(x, 0.76, -3.0), Vector3(x, 0, 2.0)]]:
			var p: PackedVector3Array = _b.nav.path(q[0], q[1])
			_check(p.size() > 0 and p[-1].distance_to(q[1]) < 0.6 and _long(p) < 15.0, "%s -> %s is %.0f m long" % [q[0], q[1], _long(p)])
	for q: Array in [[Vector3(3.0, 0.1, 2.6), Vector3(3.4, 0.76, -3.0)], [Vector3(3.0, 0.8, -3.0), Vector3(3.2, 0.0, 2.4)], [Vector3(-17.0, 0.1, -8.0), Vector3(-17.0, 0.76, -3.0)]]:
		guard.stop()
		await _frames(90)
		guard.global_position = q[0]
		await _frames(5)
		guard.go_to(q[1], true)
		await _frames(360)
		var at := guard.global_position
		_check(absf(at.y - q[1].y) < 0.2 and Vector2(at.x - q[1].x, at.z - q[1].z).length() < 2.8, "over the platform edge %s -> %s: got to %s" % [q[0], q[1], at])

func _long(p: PackedVector3Array) -> float:
	var l := 0.0
	for i in range(1, p.size()):
		l += p[i].distance_to(p[i - 1])
	return l

func _go(to: Vector2, what: String) -> void:
	var from := _player.global_position
	var d := to - Vector2(from.x, from.z)
	_player.rotation.y = atan2(-d.x, -d.y)
	Input.action_press("move_forward")
	for i in 900:
		await physics_frame
		var p := _player.global_position
		if Vector2(p.x - from.x, p.z - from.z).dot(d.normalized()) >= d.length():
			break
	Input.action_release("move_forward")
	await _frames(12)
	var e := _player.global_position
	_check(Vector2(e.x, e.z).distance_to(to) < 0.6, "%s: ended at %s, wanted %s" % [what, e, to])

func _walk_over() -> void:
	_player.global_position = Vector3(21.5, 0.8, -6.1)
	_player.velocity = Vector3.ZERO
	await _frames(5)
	await _go(Vector2(31.5, -6.1), "up from the platform")
	_check(absf(_player.global_position.y - DECK) < 0.1, "not on the deck: %s" % _player.global_position)
	await _go(Vector2(31.5, 20.1), "over the tracks")
	await _go(Vector2(42.3, 20.1), "down the north stairs")
	_check(_player.global_position.y < 0.2, "not on the ground: %s" % _player.global_position)
	await _go(Vector2(42.3, 28.8), "path to the road")
	await _go(Vector2(28.6, 28.8), "path along the road")
	await _go(Vector2(28.6, 33.0), "onto the road")
	await _go(Vector2(26.4, 33.0), "up to the bar of the east gate")
	await _go(Vector2(28.6, 33.0), "back out of the gate")
	await _go(Vector2(28.6, 28.8), "back to the path")
	await _go(Vector2(42.3, 28.8), "back along the road")
	await _go(Vector2(42.3, 20.1), "back to the stairs")
	await _go(Vector2(31.5, 20.1), "up the north stairs")
	await _go(Vector2(31.5, -6.1), "back over the tracks")
	await _go(Vector2(21.5, -6.1), "down to the platform")
	_check(absf(_player.global_position.y - 0.76) < 0.1, "not on the platform: %s" % _player.global_position)

# Running and jumping at the railing from everywhere: you stay up there.
func _railing() -> void:
	for q: Array in [[Vector3(31.5, DECK, 7.0), 90.0], [Vector3(31.5, DECK, 7.0), -90.0], [Vector3(31.5, DECK, -5.0), 0.0], [Vector3(31.5, DECK, 19.0), 180.0],
			[Vector3(27.0, 4.4, -6.1), 0.0], [Vector3(27.0, 4.4, -6.1), 180.0], [Vector3(37.0, 3.7, 20.1), 0.0], [Vector3(37.0, 3.7, 20.1), 180.0]]:
		_player.global_position = q[0] + Vector3.UP * 0.05
		_player.velocity = Vector3.ZERO
		_player.rotation.y = deg_to_rad(q[1])
		await _frames(5)
		Input.action_press("move_forward")
		Input.action_press("sprint")
		for i in 8:
			var ev := InputEventAction.new()
			ev.action = "jump"
			ev.pressed = true
			Input.parse_input_event(ev)
			Input.action_press("jump")
			await _frames(12)
			Input.action_release("jump")
			await _frames(18)
		Input.action_release("sprint")
		Input.action_release("move_forward")
		await _frames(30)
		var e := _player.global_position
		var on := Rect2(30.6, -7, 1.8, 28).has_point(Vector2(e.x, e.z)) or Rect2(22.0, -7, 8.7, 1.8).has_point(Vector2(e.x, e.z)) or Rect2(32.3, 19.2, 9.6, 1.8).has_point(Vector2(e.x, e.z))
		_check(on, "jumped off the bridge from %s facing %d: ended at %s" % [q[0], q[1], e])
