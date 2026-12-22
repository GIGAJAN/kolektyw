# Headless test of the first electrical box of depot 6 (#846, fuse_box.gd): it hangs on its wall with a collider; holding E in
# front of it opens it and Esc closes it; a pulled part goes into the bag and leaves its spot; a part too heavy for the bag
# stays with a line saying why; reopening and save/load keep the spot empty; in a room a guest's box loses what the host took;
# the tree is never paused.
#   godot --headless --fixed-fps 60 --path godot -s res://test/fuse_box_test.gd
# Prints "FUSE BOX OK" (exit 0) or "FUSE BOX FAIL: <reason>" (exit 1).
extends SceneTree

var _place: Node3D
var _player: CharacterBody3D
var _box: Node3D
var _gs: Node

func _initialize() -> void:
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

func _fail(why: String) -> void:
	print("FUSE BOX FAIL: ", why)
	quit(1)

func _wait(seconds: float) -> void:
	for i in int(ceil(seconds * 60.0)):
		await physics_frame
		await process_frame

func _key(code: Key) -> void:
	for down: bool in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = code
		e.keycode = code
		e.pressed = down
		Input.parse_input_event(e)
		await _wait(0.05)

func _open_by_e() -> bool:
	Input.action_press("interact")
	await _wait(1.5)
	Input.action_release("interact")
	await _wait(0.8)
	return _box.is_open()

func _run() -> void:
	await _wait(0.5)
	_player = _place.get_node("Player") as CharacterBody3D
	_box = _place.get_node_or_null("FuseBox_b1") as Node3D
	if _box == null:
		return _fail("no FuseBox_b1 in depot6")
	print("box at ", _box.position, " facing ", _box.global_basis.z)
	if _box.get_node_or_null("Solid") == null:
		return _fail("no collider")
	if _box.parts.size() != 4:
		return _fail("expected 4 parts, have %d" % _box.parts.size())

	# a metre in front of it, looking at it
	var front := _box.global_position + _box.global_basis.z * 1.1
	_player.position = Vector3(front.x, 0.02, front.z)
	_player.rotation.y = atan2(_box.global_basis.z.x, _box.global_basis.z.z)
	(_player.get_node("Head") as Node3D).rotation.x = -0.2
	_place.update_cells()
	await _wait(0.6)
	var space := _player.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(front, _box.global_position + _box.global_basis.z * 0.02 - Vector3(0, 0.3, 0), 1, [_player.get_rid()])
	var hit := space.intersect_ray(q)
	if hit.is_empty() or (hit["collider"] as Node).get_parent() != _box:
		return _fail("something else is in front of the box: %s" % str(hit))
	if _player.interactor.aimed == null:
		return _fail("the crosshair finds nothing on the box")
	if not await _open_by_e():
		return _fail("holding E did not open it")
	if paused:
		return _fail("the tree is paused")
	if _player.is_physics_processing():
		return _fail("the player still walks while the box is open")
	await _key(KEY_ESCAPE)
	await _wait(0.8)
	if _box.is_open() or not _player.is_physics_processing() or not _player.interactor.is_physics_processing():
		return _fail("Esc did not close it and give the player back")

	# take one thing with Enter: into the bag, weight on the bag, spot empty
	if not await _open_by_e():
		return _fail("second open")
	var kg: float = _gs.bag_weight()
	await _key(KEY_ENTER)
	await _wait(2.0)
	if _gs.state["bag"] != ["relay_silver"] or absf(_gs.bag_weight() - kg - 0.3) > 0.001:
		return _fail("bag after Enter: %s %.2f kg" % [_gs.state["bag"], _gs.bag_weight()])
	if _box.parts.has("b1_k1") or not _gs.is_picked("depot", "b1_k1"):
		return _fail("spot b1_k1 not emptied")
	if paused:
		return _fail("the tree is paused after a pull")

	# too heavy: stays, with a line
	var fill: Array = _gs.state["bag"]
	while _gs.bag_fits("scrap_rod"):
		fill.append("scrap_rod")
	while _gs.bag_fits("relay_silver"):
		fill.append("relay_silver")
	var n := fill.size()
	_box.pick("b1_k4")   # the cable, 3 kg
	await _wait(2.0)
	if not _box.parts.has("b1_k4") or (_gs.state["bag"] as Array).size() != n or _box.line == "":
		return _fail("a heavy part: kept %s, line '%s'" % [_box.parts.has("b1_k4"), _box.line])
	_gs.state["bag"] = []

	# caught or hurt: out of the box
	_player.health.hurt("arms", 1.0)
	await _wait(1.0)
	if _box.is_open() or not _player.is_physics_processing():
		return _fail("a hit did not close the box")

	# reopen, then save and load: the emptied spot stays empty
	if not await _open_by_e():
		return _fail("open after the hit")
	if _box.parts.size() != 3:
		return _fail("reopened with %d parts" % _box.parts.size())
	await _key(KEY_ESCAPE)
	await _wait(0.8)
	_gs.save_game()
	_gs.reset_state()
	_gs.load_game()
	var walls := []
	for z in _place.zones.values():
		for bx in z.boxes:
			walls.append([bx[0], bx[1]])
	var cfg: Dictionary = load("res://scripts/game_data.gd").load_data("depot6/boxes")
	var again: Node3D = load("res://scripts/fuse_box.gd").new()
	again.setup(cfg, cfg["BOXES"][0], walls)
	_place.add_child(again)
	if again.parts.has("b1_k1") or again.parts.size() != 3:
		return _fail("after load the box holds %s" % str(again.parts.keys()))

	# a room: the host's take reaches a guest's box as "gone"
	if NetLoot._spot_item("depot", "b1_k3") != "circuit_board":
		return _fail("net_loot does not know the box's spots")
	var loot := NetLoot.new()
	root.add_child(loot)
	var guest_part: Node3D = again.parts["b1_k3"]
	loot.register(guest_part)
	loot._on_answer("depot", "b1_k3", false, false)
	await _wait(0.2)
	if again.parts.has("b1_k3") or not _gs.is_picked("depot", "b1_k3") or (_gs.state["bag"] as Array).has("circuit_board"):
		return _fail("the guest still sees what the host took")
	_place.queue_free()   # freed before quitting, so nothing is reported as leaked
	loot.queue_free()
	await _wait(0.5)
	print("FUSE BOX OK")
	quit(0)
