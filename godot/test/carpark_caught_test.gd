# Being caught on the car park (#1005), on the real place with the real player on the keys: the watchman cuffs you, you are
# left beside the booth, the bag is in the crate, the dog leaves you be; you walk cuffed to the forced garage door, rub
# through (the depot's numbers), take the bag back from the crate, get caught once more, and ride off on the bike.
#   godot --headless --path godot --fixed-fps 60 -s res://test/carpark_caught_test.gd        prints "CARPARK CAUGHT OK"
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const BAG := ["bottle", "bottle"]

var _bad := 0
var _place: Node3D
var _player: CharacterBody3D
var _cuffs: Node
var _watch: Node
var _brain: GuardBrain
var _dog: DogBrain
var _gs: Node
var _data: Dictionary

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	var places := root.get_node("Places")
	places.autostart = false
	places.current = "carpark"
	_gs = root.get_node("GameState")
	_gs.reset_state()
	seed(1005)
	_data = GameData.load_data("carpark/caught")
	_place = (load("res://scenes/places/carpark.tscn") as PackedScene).instantiate()
	root.add_child(_place)
	current_scene = _place
	_run.call_deferred()

func _check(ok: bool, what: String) -> void:
	if not ok:
		_bad += 1
		print("FAIL: ", what)

func _wait(seconds: float) -> void:
	for i in int(round(seconds * 60.0)):
		await physics_frame
		await process_frame

func _until(done: Callable, most: float) -> bool:
	for i in int(most * 60.0):
		if done.call():
			return true
		await physics_frame
		await process_frame
	return false

static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

# Along the walkable mesh to `goal`, on the keys, until within `near` metres of it.
func _walk_to(goal: Vector3, near: float, run := false) -> void:
	var path := NavigationServer3D.map_get_path(_place.get_world_3d().navigation_map, _player.global_position, goal, true)
	if run:
		Input.action_press("sprint")
	Input.action_press("move_forward")
	for i in path.size():
		var p := path[i]
		var close := near if i == path.size() - 1 else 0.3
		var frames := 0
		while _flat(_player.global_position, p) > close and _flat(_player.global_position, goal) > near and frames < 2400:
			_player.rotation.y = atan2(_player.global_position.x - p.x, _player.global_position.z - p.z)
			await physics_frame
			await process_frame
			frames += 1
	Input.action_release("move_forward")
	Input.action_release("sprint")
	await _wait(0.3)
	_check(_flat(_player.global_position, goal) <= near + 0.4, "cannot walk to %s (at %s)" % [goal, _player.global_position])

# Looks at the point and presses E once.
func _use(at: Vector3) -> String:
	var head := _player.get_node("Head") as Node3D
	var eye := (_player.get_node("Head/Camera3D") as Camera3D).global_position
	var to := at - eye
	_player.rotation.y = atan2(-to.x, -to.z)
	head.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())
	await _wait(0.3)
	var aimed: Interactable = null
	for n in _player.get_children():
		if n.get("aimed") != null:
			aimed = n.get("aimed")
	var prompt := "" if aimed == null else String(aimed.prompt_text)
	Input.action_press("interact")
	await _wait(0.1)
	Input.action_release("interact")
	head.rotation.x = 0.0
	return prompt

# Walks in upright through the gate and stands in the lamp light until he has you.
func _get_caught() -> void:
	_brain.peace.clear()
	_dog.peace.clear()
	await _walk_to(Vector3(5.0, 0, 3.0), 0.6)
	var got := await _until(func() -> bool: return _cuffs.cuffed, 90.0)
	_check(got, "standing in the lamp light: not caught (%s)" % _brain.state)
	await _wait(0.2)

func _left_by_booth() -> void:
	var at := Vector3(_data["at"][0], 0, _data["at"][1])
	_check(_flat(_player.global_position, at) < 0.3, "not left at the data's spot: %s" % _player.global_position)
	_check((_gs.state["bag"] as Array).is_empty(), "bag not taken: %s" % [_gs.state["bag"]])
	_check((_gs.state["confiscated"] as Dictionary).get("carpark", []) == BAG, "crate holds %s" % [_gs.state["confiscated"]])
	var crate: Node3D = _place.get_node("CuffProps").crate_node()
	_check((crate.get_node("Spot") as Interactable).enabled, "the full crate offers nothing")

# Rubs at the edge with the depot's numbers: strokes on the beat, A and D in turn.
func _rub_free() -> void:
	var edge: Node3D = _place.get_node("CuffProps").edge_node(0)
	await _walk_to(edge.global_position, 1.3)
	var prompt := await _use(edge.global_position + Vector3.UP * 0.35)
	var rub: Node = _cuffs.get("rubbing")
	_check(rub != null, "E at the edge does not start rubbing (aimed: '%s')" % prompt)
	if rub == null:
		return
	rub.set_process(false)
	var c: Dictionary = GameData.load_data("cuffing")["RUB"]
	for i in int(c["strokes"]):
		var b: float = rub.call("beat")
		var t := (floorf(rub.get("time") / b) + 0.5) * b
		while t <= rub.get("time") + 0.001:
			t += b
		rub.call("step", t - rub.get("time"))
		rub.call("press", -1 if i % 2 == 0 else 1)
	_check(not _cuffs.cuffed, "%d strokes do not take the cuffs off" % int(c["strokes"]))
	await _wait(0.5)

func _take_back() -> void:
	_brain.leave_alone(_player, 1000.0)   # whether it can be done under his nose is for play; here: that it can be done
	_dog.leave_alone(_player, 1000.0)
	var crate: Node3D = _place.get_node("CuffProps").crate_node()
	await _walk_to(crate.global_position + Vector3(-1.2, 0, 0), 0.4)
	var prompt := await _use(crate.global_position + Vector3.UP * 0.35)
	_check(_gs.state["bag"] == BAG, "bag after the crate: %s (aimed: '%s')" % [_gs.state["bag"], prompt])
	_check((_gs.state["confiscated"] as Dictionary).get("carpark", []).is_empty(), "crate not emptied")

func _run() -> void:
	await _wait(9.0)   # past his arrivalGrace and the dog's
	_player = _place.get_node("Player")
	_cuffs = _player.get_node("Cuffs")
	_watch = _place.get_node("Guards")
	_brain = _watch.brains[0]
	_dog = _watch.dogs[0]
	_place.get_node("RaidRun").remaining = 100000.0
	for id: String in BAG:
		_check(_gs.bag_add(id), "cannot put %s in the bag" % id)
	var at := Vector3(_data["at"][0], 0, _data["at"][1])
	var crate_at: Vector3 = _place.get_node("CuffProps").crate_node().global_position
	var edge_at: Vector3 = _place.get_node("CuffProps").edge_node(0).global_position
	var from_peg := _flat(at, _dog.post)
	var to_edge := _flat(at, edge_at)
	_check(from_peg > _dog.chain + 1.7, "the spot is %.1f m from the peg: in the dog's reach" % from_peg)
	_check(to_edge >= 12.0 and to_edge <= 25.0, "the edge is %.1f m from the spot" % to_edge)
	var from_seat: Vector3 = crate_at - _watch.seat
	var off_axis := rad_to_deg(Vector2(from_seat.x, from_seat.z).angle_to(Vector2(-1, 0)))
	print("  spot %.1f m from the dog's peg (chain %.0f m), %.1f m to the edge; crate %.1f m from the peg, %.1f m and %.0f deg off the window's line from his chair" % [from_peg, _dog.chain, to_edge, _flat(crate_at, _dog.post), _flat(crate_at, _watch.seat), absf(off_axis)])

	# The crate: solid to you, not in the watchman's way (his walk and sight stay as without it).
	var box := PhysicsRayQueryParameters3D.create(crate_at + Vector3(-1.0, 0.2, 0), crate_at + Vector3(0, 0.2, 0), _player.collision_mask)
	box.exclude = [_player.get_rid()]
	_check(not _place.get_world_3d().direct_space_state.intersect_ray(box).is_empty(), "you walk through the crate")
	box.collision_mask = _watch.guards[0].collision_mask
	_check(_place.get_world_3d().direct_space_state.intersect_ray(box).is_empty(), "the crate is in the watchman's way")

	await _get_caught()
	_left_by_booth()
	var bites := _dog.bites
	var chased := [false]
	await _until(func() -> bool:
		chased[0] = chased[0] or _brain.state == "chase"
		return false, 30.0)
	_check(_dog.bites == bites and not chased[0] and _cuffs.cuffed, "30 s cuffed: %d bites, chased %s" % [_dog.bites - bites, chased[0]])
	_check(_flat(_player.global_position, at) < 0.5, "moved off the spot by himself: %s" % _player.global_position)

	await _rub_free()
	await _take_back()

	# Again in the same raid: everything into the crate again, left by the booth again, and out again.
	await _get_caught()
	_left_by_booth()
	await _rub_free()
	await _take_back()

	var door: Node3D = _place.get_node("BikeDoor")
	await _walk_to(door.global_position * Vector3(1, 0, 1) + Vector3(-1.2, 0, -0.6), 0.6)
	var prompt := await _use(door.global_position)
	await _until(func() -> bool: return bool(_place.get_node("RaidRun").get("_leaving")), 1.0)   # the hand pushes first
	_check(bool(_place.get_node("RaidRun").get("_leaving")), "cannot leave by the bike (aimed: '%s')" % prompt)
	_check(_gs.state["bag"] == BAG, "left without the bag: %s" % [_gs.state["bag"]])
	print("CARPARK CAUGHT OK" if _bad == 0 else "CARPARK CAUGHT FAILED: %d" % _bad)
	quit(0 if _bad == 0 else 1)
