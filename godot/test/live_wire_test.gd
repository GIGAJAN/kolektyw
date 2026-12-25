# Headless test of the live traction wire (#768, live_wire.gd) in depot 6:
#   godot --headless --fixed-fps 60 --path godot -s res://test/live_wire_test.gd
# Checks: the live wire hangs 1.2-1.6 m over the wagon roof and no other line is live; the ladder gets you up; on the ground
# under it, crouched under it and under a dead span nothing happens; the caption shows once; standing at the edge burns the
# arms by the data's amount (again only after the cooldown); walking into it ends the raid once through the knock-out;
# the crack reaches a guard near it, not one far away; night sparks come only at night.
# Prints "LIVE WIRE OK" (exit 0) or "LIVE WIRE FAIL: <reason>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const ROOF := 4.76

var _fails: Array[String] = []
var _place: Node3D
var _player: CharacterBody3D
var _wire: Node3D
var _gs: Node
var _cfg: Dictionary

func _initialize() -> void:
	load("res://scripts/depot6/depot6_guards.gd").set("roll_places", false)  # walks laid out with the guards on their own beats (#1117)
	DirAccess.remove_absolute("user://save.json")
	var places := root.get_node_or_null("Places")
	if places != null:
		places.autostart = false
		places.current = "depot"
	_gs = root.get_node("GameState")
	_gs.reset_state()
	_place = (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(_place)
	current_scene = _place
	_run.call_deferred()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _wait(seconds: float) -> void:
	for i in int(ceil(seconds * 60.0)):
		await physics_frame
		await process_frame

func _put(at: Vector3) -> void:
	_player.velocity = Vector3.ZERO
	_player.global_position = at
	_player.reset_physics_interpolation()
	await _wait(0.4)

func _arms() -> float:
	return float(_player.health.hp("arms"))

func _run() -> void:
	await _wait(1.0)
	_cfg = GameData.load_data("health")["WIRE"]
	_player = get_first_node_in_group("player") as CharacterBody3D
	_wire = _place.find_child("LiveWire", true, false)
	for g in get_nodes_in_group("guard"):  # the patrols stay out of the measuring; two are put back for the noise
		g.process_mode = Node.PROCESS_MODE_DISABLED
	if _wire == null or _player == null:
		_check(false, "no LiveWire or no player in depot 6")
		_finish()
		return

	var live: Array = Depot6Catenary.layout()["lines"].filter(func(l: Dictionary) -> bool: return l["live"])
	_check(live.size() == 1 and live[0]["id"] == "siding", "live lines: %s" % [live.map(func(l: Dictionary) -> String: return l["id"])])
	var lo := INF
	var hi := -INF
	for i in 1300:  # over the roof of the first wagon and the second
		var x := -0.5 + i * 0.018
		var up := float((_wire.nearest(Vector3(x, ROOF, 17.0))["at"] as Vector3).y) - ROOF
		lo = minf(lo, up)
		hi = maxf(hi, up)
	print("wire over the wagon roofs: %.2f..%.2f m" % [lo, hi])
	_check(lo >= 1.2 and hi <= 1.6, "wire %.2f..%.2f m over the roofs" % [lo, hi])

	# the ladder at the west end of the first wagon arrives on its roof
	var ladder: Node3D = null
	for l in _place.find_children("*", "Node3D", true, false):
		if l is Ladder and (l as Ladder).base.distance_to(Vector3(-5.1, 0.0, 17.0)) < 0.5:
			ladder = l
	_check(ladder != null, "no ladder at the wagon")
	if ladder != null:
		await _put((ladder as Ladder).exit)
		_check(absf(_player.global_position.y - ROOF) < 0.1, "ladder exit: feet at %.2f, roof %.2f" % [_player.global_position.y, ROOF])
		_check(_player.health.hp("arms") == _player.health.max_hp("arms") and _wire.burns == 0, "stepping off the ladder burns")

	var at: Vector3 = _wire.nearest(Vector3(4.0, ROOF, 17.0))["at"]
	var z := at.z
	var full := _arms()
	await _put(Vector3(4.0, 0.0, 8.6 + 0.0))  # warm up away from it
	await _put(Vector3(16.5, 0.05, z + 2.0))
	await _put(Vector3(8.95 + 0.3, 0.02, z))  # on the ground, in the gap between the wagons, right under the wire
	_check(_arms() == full and _wire.burns == 0 and not _wire.touched, "on the ground under the wire: arms %.0f, burns %d" % [_arms(), _wire.burns])
	_check(_wire.closeness == 0.0, "on the ground the crackle is on: %.2f" % _wire.closeness)
	var dead: Vector3 = Depot6Catenary.layout()["lines"][0]["spans"][3]["contact"][2]
	await _put(dead - Vector3(0, 1.4, 0))
	_check(_arms() == full and _wire.burns == 0 and not _wire.touched, "a dead span burns")

	Input.action_press("crouch_hold")
	await _put(Vector3(4.0, ROOF + 0.02, z + 0.9))
	await _put(Vector3(4.0, ROOF + 0.02, z))
	await _wait(1.0)
	_check(_arms() == full and _wire.burns == 0 and not _wire.touched, "crouched under it: arms %.0f, burns %d, touched %s" % [_arms(), _wire.burns, _wire.touched])
	_check(_wire.warned == 1 and _wire.closeness > 0.0, "warning: shown %d times, closeness %.2f" % [_wire.warned, _wire.closeness])
	await _put(Vector3(4.0, ROOF + 0.02, z + 1.4))  # still crouched, out of the edge
	Input.action_release("crouch_hold")

	# guards: one 12 m from the wire, one far across the yard
	var guards := get_nodes_in_group("guard")
	_check(guards.size() >= 2, "%d guards" % guards.size())
	var near_g := guards[0] as Node3D
	var far_g := guards[1] as Node3D
	for pair: Array in [[near_g, Vector3(4.0, 0.0, 5.0)], [far_g, Vector3(-60.0, 0.0, 120.0)]]:
		var g := pair[0] as Node3D
		g.global_position = pair[1]
		var brain := g.get_node("Brain")
		brain.age = 100.0
		brain.state = "patrol"

	await _wait(0.5)
	_check(_wire.burns == 0, "1.4 m beside it burns")
	for g: Node3D in [near_g, far_g]:
		g.process_mode = Node.PROCESS_MODE_INHERIT
	var near_state := String(near_g.get_node("Brain").state)
	var far_state := String(far_g.get_node("Brain").state)
	await _put(Vector3(4.0, ROOF + 0.02, z + 0.8))  # standing at the edge
	_check(_wire.burns == 1 and full - _arms() == float(_cfg["burnArms"]), "at the edge: %d burns, arms %.0f -> %.0f" % [_wire.burns, full, _arms()])
	_check(String(near_g.get_node("Brain").state) != near_state, "a guard 12 m away did not notice the crack (%s)" % near_state)
	_check(String(far_g.get_node("Brain").state) == far_state, "a guard across the yard noticed the crack")
	for g: Node3D in [near_g, far_g]:
		g.process_mode = Node.PROCESS_MODE_DISABLED
	await _wait(1.0)
	_check(_wire.burns == 1, "burnt again inside the cooldown")
	await _put(Vector3(4.0, ROOF + 0.02, z + 1.4))

	_gs.state["health"] = {}
	var heard: int = _wire.burns
	_wire._cool = 0.0
	var run := _place.get_node("RaidRun")
	_check(run.running, "the raid is not running")
	Input.action_press("move_forward")
	_player.rotation.y = 0.0  # looking -z, towards the wire
	var lowest := 100.0
	for i in 90:
		await physics_frame
		await process_frame
		if not _wire.touched:
			lowest = minf(lowest, _arms())
	Input.action_release("move_forward")
	_check(_wire.burns == heard + 1 and lowest == _player.health.max_hp("arms") - float(_cfg["burnArms"]), "walking in: burns %d, arms low %.0f" % [_wire.burns - heard, lowest])
	_check(_wire.touched, "walking into the wire did not touch it (z %.2f, wire %.2f)" % [_player.global_position.z, z])
	_check(not run.running, "the raid goes on after touching the wire")
	_check(_place.find_children("Knockout*", "Node", false, false).size() == 1, "knock-outs: %d" % _place.find_children("Knockout*", "Node", false, false).size())
	var wake: Dictionary = GameData.load_data("health")["KNOCKOUT"]["wake"]
	_check(_arms() == float(wake["arms"]) and _player.health.hp("legs") == float(wake["legs"]), "you wake with the knock-out HP")
	_check(_wire.warned == 1, "warned %d times" % _wire.warned)

	for night: Array in [[12 * 60, false], [1 * 60, true]]:
		_gs.state["minutes"] = night[0]
		var before: int = _wire.sparks
		for i in 40:
			_wire._process(1.0)
		_check((_wire.sparks > before) == night[1], "sparks at %02d:00: %d" % [int(night[0]) / 60, _wire.sparks - before])
	_finish()

func _finish() -> void:
	if _fails.is_empty():
		print("LIVE WIRE OK")
		quit(0)
	else:
		for f in _fails:
			print("LIVE WIRE FAIL: ", f)
		quit(1)
