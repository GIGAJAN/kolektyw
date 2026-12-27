# Headless test of the cuffed state (#241 stage 1: scripts/cuffs.gd, cuff_props.gd, wire_pick.gd, RaidRun.cuffed, the 30 s peace).
#   godot --headless --path godot -s res://test/cuffed_state_test.gd
# A small world (floor, walkable mesh) with the REAL player scene, a RaidRun, the crate and wires, a guard with his brain and a dog.
# Proves: (1) after a catch and the finished scene the raid runs on and the bag is empty; (2) the crate holds exactly what was
# taken and a second catch adds to it; (3) cuffed: scrap, door, crate, ladder, throw and torch refused, exit and wire allowed;
# (4) guard and dog sense NOTHING of that player for peaceSeconds (others are fair game); after it a cuffed man still does not
# fill the guard's awareness (#957, cuffed_left_alone_test.gd), a freed one does; (5) the pick: holding
# the sweet spot frees you, a fast mouse breaks the wire; (6) the freed player takes his things back out of the crate;
# (7) depot 6: every wire spot lies on the floor, in free air and can be walked to from the start; no crate stands there, and
# what a guard takes is gone for good (#1117). The crate of cases 1, 2 and 6 is the test's own.
# Prints "CUFFED OK" (exit 0) or "CUFFED FAIL: <reason>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const InteractableScript := preload("res://scripts/interactable.gd")
const PickupScript := preload("res://scripts/pickup_item.gd")
const RaidRunScript := preload("res://scripts/raid_run.gd")
const CuffPropsScript := preload("res://scripts/cuff_props.gd")

class Other extends Node3D:   # a friend in multiplayer: a second "player" the peace does not cover
	var stealth_visibility := 0.0
	var stealth_noise := 0.0
	var stealth_light := 0.0
	var stealth_move := "still"

const DT := 1.0 / 30.0

var _fails: Array[String] = []
var _gs: Node
var _world: Node3D
var _player: CharacterBody3D
var _cuffs: Node
var _raid: Node3D
var _props: Node3D
var _guard: GuardPatrol
var _brain: GuardBrain
var _dog: DogBrain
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

func _run() -> void:
	root.get_node("Places").set("autostart", false)
	_gs = root.get_node("GameState")
	_gs.reset_state()
	_cfg = GameData.load_data("cuffing")
	await process_frame   # nodes added before the first frame are not ready yet
	await _build_world()
	await _case_catch()
	await _case_refused()
	await _case_peace()
	await _case_pick()
	await _case_crate()
	await _case_second_catch()
	_world.queue_free()
	await _frames(3)
	await _case_depot6()
	if _fails.is_empty():
		print("CUFFED OK")
		quit(0)
	else:
		for f in _fails:
			printerr("CUFFED FAIL: " + f)
		quit(1)

func _build_world() -> void:
	_world = Node3D.new()
	root.add_child(_world)
	current_scene = _world
	var floor_body := StaticBody3D.new()
	var fs := CollisionShape3D.new()
	var fb := BoxShape3D.new()
	fb.size = Vector3(100, 1, 100)
	fs.shape = fb
	floor_body.position = Vector3(0, -0.5, 0)
	floor_body.add_child(fs)
	_world.add_child(floor_body)
	var nm := NavigationMesh.new()
	nm.vertices = PackedVector3Array([Vector3(-45, 0, -45), Vector3(45, 0, -45), Vector3(45, 0, 45), Vector3(-45, 0, 45)])
	nm.add_polygon(PackedInt32Array([0, 1, 2, 3]))
	var region := NavigationRegion3D.new()
	region.navigation_mesh = nm
	_world.add_child(region)
	var n := 0
	while NavigationServer3D.map_get_iteration_id(_world.get_world_3d().navigation_map) == 0 and n < 120:
		await physics_frame
		n += 1
	_player = (load("res://scenes/player.tscn") as PackedScene).instantiate() as CharacterBody3D
	_world.add_child(_player)
	_cuffs = _player.get_node("Cuffs")
	_raid = RaidRunScript.new()
	_raid.set("place_id", "depot")
	_raid.set("vehicle_position", Vector3(30, 0, 30))
	_world.add_child(_raid)
	_props = CuffPropsScript.new()
	_props.set("place_id", "test")
	_props.set("data", {"crate": {"pos": [8, 0, 8], "yawDeg": 0}, "wires": [[-8, 0, 8], [-10, 0, 8]]})
	_world.add_child(_props)
	var tuning: Dictionary = GameData.load_data("depot6/guards")["tuning"]
	var def := {"id": "T", "variant": "suchar", "speed": 1.6, "runSpeed": 3.05, "start": 0, "route": [{"x": 0, "z": -6, "pause_s": 1000.0, "look_yaw": 180}]}
	_guard = GuardPatrol.create(def, tuning, true)
	_world.add_child(_guard)
	_guard.drive_enabled = false
	_brain = GuardBrain.attach(_guard)
	_brain.set_physics_process(false)
	_brain.cfg["arrivalGrace"] = 0.0
	_dog = DogBrain.attach(_guard)
	_dog.set_physics_process(false)
	_dog.cfg["arrivalGrace"] = 0.0
	await _frames(10)
	_player.get_node("Stealth").set_physics_process(false)   # the test sets the levels itself

# Catches the player and plays the cuffing scene to its end, by hand. Returns how long it took.
func _catch() -> float:
	_player.global_position = Vector3(0, 0, 0)
	_guard.global_position = Vector3(0, 0, -1.2)
	_brain.peace.clear()
	_brain._catch(_player)
	_check(_cuffs.grabbed and not _player.get("hands_free"), "during the scene the hands should already be held")
	var way_out := InteractableScript.new() as Interactable
	way_out.usable_cuffed = true
	_check(not _player.call("may_use", way_out), "while he is cuffing you not even the way out may be used")
	way_out.free()
	var t := 0.0
	while _brain.state == "caught" and t < 8.0:
		_brain.tick(DT, [_player])
		t += DT
	await _frames(2)
	return t

func _bag() -> Array:
	return _gs.state["bag"]

func _crate_list() -> Array:
	return (_gs.state["confiscated"] as Dictionary).get("test", [])

# ---- 1 + 2: caught, the raid goes on --------------------------------------------------------------------------

func _case_catch() -> void:
	for id in ["medal", "extension_cord", "stone"]:
		_gs.bag_add(id)
	var t := await _catch()
	_check(_raid.running and not _raid._leaving, "(1) the raid should still be running after the catch")
	_check(_bag().is_empty(), "(1) the bag should be empty, is %s" % str(_bag()))
	_check(_cuffs.cuffed and not _cuffs.grabbed, "(1) the player should be cuffed after the scene")
	_check(_player.is_physics_processing() and _player.is_processing_input(), "(1) control should be handed back")
	_check(_brain.state == "return", "(1) the guard should go back to his beat, is %s" % _brain.state)
	var says := _guard.get_node_or_null("Says") as Label3D
	_check(says != null and says.visible and says.text == "Spadaj.", "(1) the guard should say Spadaj.")
	var cam := _player.get_node("Head/Camera3D") as Camera3D
	_check(cam.basis.is_equal_approx(Basis.IDENTITY), "(1) the camera should be square on the head again after the scene")
	_check(_crate_list() == ["medal", "extension_cord", "stone"], "(2) the crate should hold exactly the taken items, holds %s" % str(_crate_list()))
	print("CUFFED case 1: scene %.1f s, raid running %s, bag %s, crate %s" % [t, _raid.running, str(_bag()), str(_crate_list())])

# ---- 3: what cuffed hands may do --------------------------------------------------------------------------------

# Turns the player so that the crosshair is on `target`, then asks the interactor what it sees.
func _look_at(target: Vector3) -> Object:
	var cam := _player.get_node("Head/Camera3D") as Camera3D
	var to := target - cam.global_position
	_player.rotation.y = atan2(-to.x, -to.z)
	(_player.get_node("Head") as Node3D).rotation.x = atan2(to.y, Vector2(to.x, to.z).length())
	await _frames(2)
	return _player.get_node("Interactor").call("_find_target")

func _thing(pos: Vector3) -> Interactable:
	var it := InteractableScript.new() as Interactable
	it.add_box(Vector3(0.5, 0.5, 0.5))
	_world.add_child(it)
	it.global_position = pos
	return it

func _key(action: String) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = preload("res://scripts/controls.gd").key_of(action) as Key
	e.pressed = true
	return e

func _case_refused() -> void:
	_player.global_position = Vector3(0, 0, 0)
	_player.velocity = Vector3.ZERO
	await _frames(4)
	var scrap := PickupScript.new()
	scrap.item_id = "medal"
	scrap.spot_id = "t1"
	scrap.place_id = "test"
	_world.add_child(scrap)
	scrap.position = Vector3(1.4, 0, 0)
	_check(await _look_at(Vector3(1.4, 0.15, 0)) == null, "(3) cuffed hands picked up scrap")
	var door := _thing(Vector3(-1.5, 1.4, 0))   # any door or crate of the future: not an exit, so refused
	_check(await _look_at(door.global_position) == null, "(3) cuffed hands opened a door")
	var ladder := Ladder.make(_world, Vector3(0, 0, 1.6), 3.0, Vector3(0, 0, 1), Vector3(0, 3, 2.4))
	_check(await _look_at(Vector3(0, 1.2, 1.9)) == null, "(3) cuffed hands took the ladder")
	ladder.queue_free()
	var exit := Node3D.new()
	exit.set_script(load("res://scripts/place_door.gd"))
	exit.set("prompt_text", "Wyjście")
	_world.add_child(exit)
	exit.position = Vector3(0, 1.4, -1.6)
	var seen: Object = await _look_at(exit.position)
	_check(seen == exit.get_node("Interactable"), "(3) the exit should be usable in cuffs, aimed %s" % str(seen))
	exit.queue_free()
	var wire := _props.call("wire_node", 0) as Node3D
	_player.global_position = wire.global_position + Vector3(1.2, 0, 0)
	await _frames(4)
	var w: Object = await _look_at(wire.global_position + Vector3(0, 0.05, 0))
	_check(w != null and (w as Interactable).usable_cuffed, "(3) the wire should be pickable in cuffs, aimed %s" % str(w))
	_player.global_position = Vector3(0, 0, 0)
	_gs.bag_add("stone")
	var throwing := _player.get_node("Throwing")
	_check(not throwing.call("begin"), "(3) cuffed hands threw a stone")
	_gs.bag_remove_at(0)
	var torch := _player.get_node("Head/Camera3D/Flashlight") as SpotLight3D
	var was := torch.visible
	_player.call("_input", _key("torch_toggle"))
	_check(torch.visible == was, "(3) cuffed hands switched the torch")
	_check(await _look_at((_props.call("crate_node") as Node3D).global_position + Vector3(0, 0.3, 0)) == null, "(3) cuffed hands opened the crate")
	# A ledge the free player could climb (a 1.2 m block right ahead): cuffed hands cannot pull up on it.
	_player.global_position = Vector3(0, 0, 0)
	_player.velocity = Vector3.ZERO
	var block := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3, 1.2, 2)
	shape.shape = box
	block.add_child(shape)
	_world.add_child(block)
	(_player as Node3D).rotation.y = 0.0   # face -z, square on to the block
	var fwd := Vector3(0, 0, -1)
	block.global_position = Vector3(0, 0.6, -1.45)
	_player.global_position = Vector3(0, 0, 0)
	await _frames(4)
	await _player.get_tree().physics_frame
	var ledge: Dictionary = _player.get("_ledge").call("find", _player, fwd, 0.0)
	_check(not ledge.is_empty(), "(3) test setup: the block should be a climbable ledge")
	_check(not _player.call("_try_ledge"), "(3) cuffed hands pulled up on a ledge")
	block.queue_free()
	_player.global_position = Vector3(0, 0, 0)
	await _frames(2)
	door.queue_free()
	scrap.queue_free()

# ---- 4: thirty seconds of peace ---------------------------------------------------------------------------------

# Ticks guard and dog for `secs`; returns [worst guard awareness, worst dog "noticed"].
func _watch(secs: float, players: Array) -> Array:
	var worst := 0.0
	var dog := 0.0
	for i in int(round(secs / DT)):
		_brain.tick(DT, players)
		_dog.tick(DT, players)
		worst = maxf(worst, maxf(_brain.spot, _brain.hear))
		dog = maxf(dog, _dog.noticed)
	return [worst, dog]

func _case_peace() -> void:
	var peace := float(_cfg["CUFFED"]["peaceSeconds"])
	_brain.peace.clear()
	_brain._enter_chase(_player)   # a guard already after you drops it when another one has cuffed you
	GuardBrain.grant_peace(self, _player, 5.0)
	_check(_brain.state == "return", "(4) a chasing guard should give up when the peace starts, is %s" % _brain.state)
	await _catch()
	# as loud and as lit as can be, 1.5 m in front of him
	var stealth := _player.get_node("Stealth")
	stealth.set("visibility", 1.0)
	stealth.set("light", 1.0)
	stealth.set("noise", 1.0)
	_guard.global_position = Vector3(0, 0, -1.5)
	_guard.rotation.y = PI
	_dog.global_position = Vector3(0.4, 0, -1.2)
	var r := _watch(peace - 0.5, [_player])
	_check(r[0] == 0.0 and _brain.best.is_empty() and _brain.state in ["return", "patrol"], "(4) the guard noticed him during the peace: %.2f, %s" % [r[0], _brain.state])
	_check(r[1] == 0.0 and _dog.best.is_empty() and _dog.state == "heel", "(4) the dog noticed him during the peace: %.2f, %s" % [r[1], _dog.state])
	var friend := Other.new()
	_world.add_child(friend)
	friend.global_position = Vector3(1.0, 0, 0.3)
	friend.stealth_visibility = 1.0
	friend.stealth_light = 1.0
	friend.stealth_noise = 1.0
	var rf := _watch(0.3, [_player, friend])
	_check(not _brain.best.is_empty() and _brain.best["player"] == friend and rf[1] > 0.0, "(4) a friend should still be fair game during the peace")
	friend.queue_free()
	_brain._go_back(false)
	_brain.spot = 0.0
	_dog.noticed = 0.0
	_dog.state = "heel"
	_dog.best = {}
	await _frames(1)
	_guard.global_position = Vector3(0, 0, -1.5)
	_guard.rotation.y = PI
	var left := float(_brain.peace.get(_player.get_instance_id(), 0.0))
	_watch(left + 0.1, [_player])
	var after := _watch(1.0, [_player])
	_check(after[0] == 0.0 and after[1] > 0.0 and _brain.state != "chase", "(4) after the peace, still cuffed: guard %.2f %s, dog %.2f" % [after[0], _brain.state, after[1]])
	_cuffs.cuffed = false
	_brain._go_back(false)
	_watch(float(_brain.cfg["freeGrace"]) + 0.1, [_player])
	var free := _watch(1.0, [_player])
	_check(free[0] > 0.0 and free[1] > 0.0, "(4) free again, both should sense him: guard %.2f, dog %.2f" % [free[0], free[1]])
	_cuffs.cuffed = true
	print("CUFFED case 4: peace %.0f s, during it guard %.2f dog %.2f; after it, cuffed, guard %.2f dog %.2f; free, guard %.2f dog %.2f" % [peace, r[0], r[1], after[0], after[1], free[0], free[1]])
	stealth.set("visibility", 0.0)
	stealth.set("noise", 0.0)
	_brain._go_back(false)

# ---- 5: the wire pick -------------------------------------------------------------------------------------------

func _take_wire() -> void:
	for i in 2:
		var w := _props.call("wire_node", i) as Node3D
		if w.visible:
			(w.get_node("Spot") as Interactable).used.emit()
			return

# Moves the pick toward the sweet spot at `speed` pixels a second.
func _creep(pick: Node, speed: float) -> void:
	for i in 600:
		var d: float = (pick.get("target") - pick.get("pos")) * pick.get("travel")
		if absf(d) < 1.0:
			return
		pick.call("move", clampf(d, -speed * DT, speed * DT))
		pick.call("step", DT)
		if not _cuffs.cuffed:
			return

func _case_pick() -> void:
	var p: Dictionary = _cfg["PICK"]
	_check(not _cuffs.call("start_pick"), "(5) picking without a wire")
	_take_wire()
	_check(_cuffs.has_wire, "(5) the wire was not picked up")
	_check(_cuffs.call("start_pick"), "(5) could not start picking")
	var pick: Node = _cuffs.picking
	pick.set_process(false)
	for i in 30:   # yanking the mouse about
		if _cuffs.picking == null:
			break
		pick.call("move", 120.0 if i % 2 == 0 else -120.0)
		pick.call("step", DT)
	_check(not _cuffs.has_wire and _cuffs.picking == null and _cuffs.cuffed, "(5) a fast mouse should break the wire and leave you cuffed")
	await _frames(2)
	_take_wire()
	_check(_cuffs.has_wire, "(5) no second wire")
	_cuffs.call("start_pick")
	pick = _cuffs.picking
	pick.set_process(false)
	_creep(pick, float(p["maxSpeedPx"]) * 0.5)
	var click := pick.get("_click") as AudioStreamPlayer
	_check(int(pick.get("clicks")) >= 1 and click != null and click.stream != null, "(5) no click on the sweet spot")
	_check(_cuffs.has_wire and _cuffs.picking != null, "(5) a slow mouse broke the wire")
	var hold := float(p["holdSeconds"])
	var held := 0.0
	while _cuffs.cuffed and held < hold + 1.0:
		pick.call("step", DT)
		held += DT
		if held < hold - 0.5:
			_check(_cuffs.cuffed, "(5) freed too early")
	_check(not _cuffs.cuffed and _player.get("hands_free"), "(5) holding the sweet spot should free you")
	var clinks := _cuffs.get_children().filter(func(c): return c is AudioStreamPlayer and (c as AudioStreamPlayer).stream != null)
	_check(clinks.size() >= 1, "(5) no sound of the cuffs dropping")
	_check(held <= hold + 2.0 * DT, "(5) freeing took %.2f s of holding, expected about %.1f" % [held, hold])
	await _frames(2)
	var scrap := PickupScript.new()
	scrap.item_id = "medal"
	scrap.spot_id = "t2"
	scrap.place_id = "test"
	_world.add_child(scrap)
	scrap.position = Vector3(1.4, 0, 0)
	_player.global_position = Vector3.ZERO
	await _frames(4)
	_check(await _look_at(Vector3(1.4, 0.15, 0)) != null, "(5) free hands should pick up scrap again")
	scrap.queue_free()
	print("CUFFED case 5: broke a wire by yanking; freed after %.2f s on the sweet spot" % held)

# ---- 6: stealing it back ----------------------------------------------------------------------------------------

func _case_crate() -> void:
	var crate := _props.call("crate_node") as Node3D
	var had := _crate_list().duplicate()
	_player.global_position = crate.global_position + Vector3(1.3, 0, 0)
	await _frames(4)
	var it: Object = await _look_at(crate.global_position + Vector3(0, 0.3, 0))
	_check(it != null and it == crate.get_node_or_null("Spot"), "(6) the freed player should be able to open the crate, aimed %s" % str(it))
	if it != null:
		(it as Interactable).used.emit()
	_check(_crate_list().is_empty(), "(6) the crate should be empty, holds %s" % str(_crate_list()))
	var bag := _bag().duplicate()
	bag.sort()
	had.sort()
	_check(bag == had, "(6) the bag should hold the things again: %s vs %s" % [str(bag), str(had)])
	print("CUFFED case 6: took back %s" % str(bag))

# ---- 2b: a second catch adds to the crate -----------------------------------------------------------------------

func _case_second_catch() -> void:
	_gs.state["bag"] = []
	_gs.state["confiscated"] = {}
	_gs.bag_add("medal")
	await _catch()
	_gs.bag_add("stone")   # (put there by the test: cuffed hands cannot)
	await _catch()
	_check(_crate_list() == ["medal", "stone"], "(2) a second catch should add to the crate, holds %s" % str(_crate_list()))
	_check(_bag().is_empty() and _raid.running and _cuffs.cuffed, "(2) after the second catch: empty bag, raid on, still cuffed")
	# A place with no crate: the things are simply gone, nothing breaks.
	_props.remove_from_group("cuff_stash")
	_gs.state["confiscated"] = {}
	_gs.bag_add("medal")
	await _catch()
	_check(_bag().is_empty() and (_gs.state["confiscated"] as Dictionary).is_empty(), "(2) with no crate the things should just disappear")
	print("CUFFED case 2: two catches added up; no crate = gone")

# ---- 7: depot 6 -------------------------------------------------------------------------------------------------

func _case_depot6() -> void:
	_gs.reset_state()
	var s := (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(s)
	current_scene = s
	var guards := s.get_node_or_null("Guards")
	var n := 0
	while (guards == null or not guards.get("done")) and n < 3000:
		await physics_frame
		n += 1
		guards = s.get_node_or_null("Guards")
	for g in get_nodes_in_group("guard"):
		(g as Node).process_mode = Node.PROCESS_MODE_DISABLED
	await _frames(5)
	var props := s.get_node_or_null("CuffProps") as Node3D
	_check(props != null, "(7) depot 6 has no CuffProps")
	if props == null:
		return
	var d: Dictionary = _cfg["PLACES"]["depot6"]
	var spots: Array = d["wires"]
	_check(not d.has("crate") and props.call("crate_node") == null and get_nodes_in_group("cuff_stash").is_empty(), "(7) depot 6 still has a crate")
	_check(s.find_children("CrateSign", "Label3D", true, false).is_empty(), "(7) a DEPOZYT sign is left in depot 6")
	_check((d["wires"] as Array).size() >= 5 and (d["wires"] as Array).size() <= 6, "(7) expected 5-6 wire spots")
	var space := (s as Node3D).get_world_3d().direct_space_state
	var map := (s as Node3D).get_world_3d().navigation_map
	var start := (s.get_node("Spawn") as Node3D).global_position
	var own: Array[RID] = [(s.get_node("Player") as CollisionObject3D).get_rid()]
	for b in props.find_children("*", "StaticBody3D", true, false):
		own.append((b as StaticBody3D).get_rid())
	for a in spots:
		var at := Vector3(a[0], a[1], a[2])
		var down := PhysicsRayQueryParameters3D.create(at + Vector3(0, 0.6, 0), at - Vector3(0, 0.6, 0), 1)
		down.exclude = own
		var hit := space.intersect_ray(down)
		_check(not hit.is_empty() and absf((hit["position"] as Vector3).y - at.y) < 0.12, "(7) %s is not on the floor: %s" % [str(at), str(hit.get("position", "nothing below"))])
		var box := BoxShape3D.new()
		box.size = Vector3(0.6, 0.3, 0.45)
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = box
		q.transform = Transform3D(Basis.IDENTITY, at + Vector3(0, 0.28, 0))
		q.collision_mask = 1
		q.exclude = own
		var walls := space.intersect_shape(q, 4)
		_check(walls.is_empty(), "(7) %s is inside something: %s" % [str(at), str(walls.map(func(h): return (h["collider"] as Node).get_path()))])
		var path := Depot6Nav.path_on(map, start, at)  # as the guards search: map_get_path gives up after 4096 polygons
		var gap := INF if path.is_empty() else Vector2(path[-1].x - at.x, path[-1].z - at.z).length()
		_check(gap <= 1.2, "(7) %s cannot be walked to from the start (path ends %.1f m short)" % [str(at), gap])
	# A real cuffing there, by the guard's own brain: the bag is emptied and nothing is stored anywhere.
	var player := s.get_node("Player") as CharacterBody3D
	var brain := (guards.get("brains") as Array)[2] as GuardBrain   # Kapiszon: he takes no money
	var man := brain.guard
	for id in ["medal", "extension_cord", "stone"]:
		_gs.bag_add(id)
	var stash := var_to_str([_gs.state["inventory"], _gs.state["dropped"], _gs.state["cart"]])
	man.global_position = player.global_position + Vector3(0, 0, -1.2)
	brain._catch(player)
	var t := 0.0
	while brain.state == "caught" and t < 8.0:
		brain.tick(DT, [player])
		t += DT
	await _frames(2)
	_check(_bag().is_empty() and player.get_node("Cuffs").cuffed, "(7) not cuffed or the bag is %s" % str(_bag()))
	_check((_gs.state["confiscated"] as Dictionary).is_empty() and var_to_str([_gs.state["inventory"], _gs.state["dropped"], _gs.state["cart"]]) == stash,
			"(7) the things were stored somewhere: %s" % str(_gs.state["confiscated"]))
	print("CUFFED case 7: depot 6 has no crate, cuffed: bag %s, confiscated %s; %d wires checked" % [
			str(_bag()), str(_gs.state["confiscated"]), (d["wires"] as Array).size()])
