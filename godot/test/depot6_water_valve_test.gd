# Headless test of the big valve of the water works (#1125, scripts/depot6/depot6_water_valve.gd): standing on its step he sees the
# wheel's prompt; holding E turns it and makes noise; letting go keeps what he did; open, the water sinks and is gone in time, the
# steps change from water to puddle, the pieces on the floors show and one goes into the bag. Before that they cannot be taken.
# A piece the player dropped into the water stays in reach. In a room of three: a guest opens it for all, a late floor learns it.
#   godot --headless --path godot --fixed-fps 60 -s res://test/depot6_water_valve_test.gd
# Prints "DEPOT6 WATER VALVE OK" (exit 0) or "DEPOT6 WATER VALVE FAIL: <reason>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const Sound := preload("res://scripts/depot6/depot6_water_sound.gd")

class FakeLever extends Node:
	var place_id := "depot"
	var box_id := "water_valve"
	var live := true
	func set_live(on: bool) -> void:
		live = on

var _fails: Array[String] = []
var _map: Node3D
var _player: CharacterBody3D
var _valve: Depot6WaterValve
var _loot: Node

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run.call_deferred()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _ticks(n: int) -> void:
	for i in n:
		await physics_frame

func _put(p: Vector3, look: Vector3) -> void:
	_player.global_position = p
	_player.velocity = Vector3.ZERO
	await _ticks(30)
	var cam := _player.get_node("Head/Camera3D") as Camera3D
	var d := look - cam.global_position
	_player.rotation.y = atan2(-d.x, -d.z)
	var head := _player.get_node("Head") as Node3D
	head.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())
	_player.set("pitch", head.rotation.x)
	await _ticks(3)

func _sunk() -> Array:
	return _loot.get_children().filter(func(n: Node) -> bool: return n is Node3D and _valve._in_basin(n.global_position) and not n.dropped)

func _takeable(n: Node) -> bool:
	return n.visible and n.get_children().any(func(c: Node) -> bool: return c is Interactable and c.enabled)

# A place to stand 0.9 m from a piece with nothing between it and his eyes: which pieces lie here is rolled anew every run, and one spot
# has the wall between two basins right to its south.
func _beside(at: Vector3) -> Vector3:
	for side: Vector3 in [Vector3(0, 0, -0.9), Vector3(0, 0, 0.9), Vector3(0.9, 0, 0), Vector3(-0.9, 0, 0)]:
		var q := PhysicsRayQueryParameters3D.create(at + side + Vector3(0, 1.7, 0), at + Vector3(0, 0.1, 0))
		q.exclude = [_player.get_rid()]
		if _map.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			return at + side + Vector3(0, 0.1, 0)
	_check(false, "nowhere to stand by the piece at %s" % at)
	return at

func _run() -> void:
	load("res://scripts/depot6/depot6_guards.gd").set("roll_places", false)
	_map = (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(_map)
	await _ticks(3)
	_player = _map.get_node("Player") as CharacterBody3D
	_valve = _map.get_node("WaterValve") as Depot6WaterValve
	_loot = _map.get_node("Loot")
	var cfg: Dictionary = GameData.load_data("depot6/water_station")["drain"]
	var sunk := _sunk()
	_check(sunk.size() >= 5, "only %d pieces in the basins" % sunk.size())
	_check(not sunk.any(_takeable), "a piece can be taken through the water")
	var mine: Node3D = _loot.spawn_dropped({"item": "bottle", "uid": "d77", "pos": [50.5, -0.6, 149.0]}, false)
	await _ticks(3)
	_check(_takeable(mine), "a piece he dropped into the water is lost")

	# on the step, eyes on the wheel
	await _put(Vector3(63.6, 0.35, 146.75), _valve.global_position)
	var hands: Node = _player.interactor
	_check(hands.aimed == _valve.it, "from the step he does not aim at the wheel but at %s" % hands.aimed)
	var stealth: Node = _player.stealth
	Input.action_press("interact")
	await _ticks(240)
	_check(absf(_valve.turned - 4.0) < 0.2, "4 s at the wheel count as %.2f" % _valve.turned)
	_check(stealth.noise >= float(cfg["noise"]["level"]) - 0.05, "turning makes noise %.2f" % stealth.noise)
	Input.action_release("interact")
	await _ticks(60)
	_check(absf(_valve.turned - 4.0) < 0.2 and not _valve.opened, "letting go lost his work: %.2f" % _valve.turned)
	_check(stealth.noise < 0.3, "hands off, still noise %.2f" % stealth.noise)
	_check(_valve.it.prompt_text == cfg["promptMore"] and is_equal_approx(_valve.level, 0.15), "after a pause: '%s', water at %.2f" % [_valve.it.prompt_text, _valve.level])
	Input.action_press("interact")
	await _ticks(300)
	_check(not _valve.opened, "open after 9 of 10 s")
	await _ticks(90)
	Input.action_release("interact")
	_check(_valve.opened and not _valve.it.enabled, "10 s of work did not open it (%.2f)" % _valve.turned)
	var floors: Node = _map.zone_nodes["water"].get_node("BasinFloors")
	var water: Node3D = _map.zone_nodes["water"].get_node("BasinWater")
	_check(String(floors.get_meta("surface")) == "water" and water.visible, "dry at once")
	var half := _valve.level
	await _ticks(int(float(cfg["drainSeconds"]) * 30.0))
	_check(_valve.level < half - 0.25 and _valve.level > -0.45, "half the time, water at %.2f" % _valve.level)
	_check(not _sunk().any(_takeable), "a piece shows with half the water in")
	await _ticks(int(float(cfg["drainSeconds"]) * 30.0) + 60)
	_check(not water.visible and String(floors.get_meta("surface")) == "puddle", "not dry in time: %.2f" % _valve.level)
	_check(_sunk().size() == sunk.size() and _sunk().all(_takeable), "dry, but not every piece can be taken")
	for n: Node3D in _sunk():
		_check(absf(n.global_position.y + 0.6) < 0.05, "piece at height %.2f" % n.global_position.y)

	# down there he takes one (the roll may have put a thick cable here, #1211)
	(root.get_node("GameState").state["tools"] as Array).append("angle_grinder")
	var one: Node3D = _sunk()[0]
	var id: String = one.spot_id
	await _put(_beside(one.global_position), one.global_position + Vector3(0, 0.1, 0))
	_check(_player.stealth.surface == "puddle", "on the drained floor he walks on %s" % _player.stealth.surface)
	_check(hands.aimed != null and hands.aimed.get_parent() == one, "he does not aim at the piece before him")
	Input.action_press("interact")
	await _ticks(3)
	Input.action_release("interact")
	await _ticks(3)
	_check(not is_instance_valid(one) and root.get_node("GameState").is_picked("depot", id), "the piece did not go into the bag")
	for k: String in ["screech", "clunk", "drain"]:
		_check(Sound.stream(k).data.size() > 20000, "no sound %s" % k)
	await _room()

	for f in _fails:
		print("DEPOT6 WATER VALVE FAIL: " + f)
	if _fails.is_empty():
		print("DEPOT6 WATER VALVE OK")
	quit(0 if _fails.is_empty() else 1)

# ---- a room: host and two guests in one process, as in fuse_box_test.gd ----

func _side(label: String) -> Node:
	var side := Node.new()
	side.name = label
	root.add_child(side)
	set_multiplayer(SceneMultiplayer.new(), NodePath("/root/" + label))
	var n: Node = load("res://scripts/net.gd").new()
	n.name = "Net"
	n.skip_upnp = true
	side.add_child(n)
	n.get_node("NetView").send_local = false
	return n

func _until(cond: Callable) -> bool:
	var end := Time.get_ticks_msec() + 4000
	while Time.get_ticks_msec() < end and not cond.call():
		await process_frame
	return cond.call()

func _room() -> void:
	var h := _side("H")
	var g1 := _side("G1")
	var g2 := _side("G2")
	var port: int = int(JSON.parse_string(FileAccess.get_file_as_string("res://data/net.json"))["NET"]["port"]) + 53
	_check(h.host("Janek", port) == OK, "host() failed")
	g1.join("127.0.0.1:%d" % port, "Ola")
	g2.join("127.0.0.1:%d" % port, "Kuba")
	_check(await _until(func() -> bool: return h.players.size() == 3 and g1.players.size() == 3 and g2.players.size() == 3), "room did not fill")
	for n in [h, g1, g2]:
		n.raid.raid_place = "depot"
	var hb := FakeLever.new()
	root.add_child(hb)
	h.loot.register_lever(hb)
	var v := Depot6WaterValve.new()   # a second, closed valve on a guest's side
	v.setup(_map.zone_nodes["water"], _loot)
	v.net_loot = g1.loot
	_map.add_child(v)
	v._on_used()
	_check(await _until(func() -> bool: return v.opened and not hb.live), "a guest's valve did not open for him and the host")
	var late := FakeLever.new()
	root.add_child(late)
	g2.loot.register_lever(late)
	_check(await _until(func() -> bool: return not late.live), "a late floor did not learn that the valve is open")
	for n in [h, g1, g2]:
		n.get_parent().queue_free()
	await _ticks(5)
