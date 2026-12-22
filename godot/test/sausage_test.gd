# Headless test of throwing a sausage to the dog (#324: scripts/throwing.gd, thrown_sausage.gd, DogBrain.lure).
#   godot --headless --path godot -s res://test/sausage_test.gd --fixed-fps 60
# (1) with no sausage the key does nothing; (2) with 2 sausages a held and released key takes one, the sausage flies and lands
# within 1 m of the aimed point, much quieter than a stone; (3) the nearest dog leaves the lead, runs to that point, eats, comes
# back to heel; a dog out of range stays.
# Prints "SAUSAGE OK" (exit 0) or "SAUSAGE FAIL: <reason>" (exit 1). The thud cannot be heard here.
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const Controls := preload("res://scripts/controls.gd")

var _fails: Array[String] = []
var _root: Node3D
var _player: CharacterBody3D
var _throwing: Throwing
var _gs: Node

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

func _count() -> int:
	return (_gs.state["bag"] as Array).count("sausage")

func _frames(n: int) -> void:
	for i in n:
		await physics_frame
		await process_frame

func _build() -> void:
	_root = Node3D.new()
	root.add_child(_root)
	var floor_ := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(160, 1, 160)
	cs.shape = bs
	floor_.add_child(cs)
	floor_.position = Vector3(0, -0.5, 0)
	_root.add_child(floor_)
	var nm := NavigationMesh.new()
	nm.vertices = PackedVector3Array([Vector3(-75, 0, -75), Vector3(75, 0, -75), Vector3(75, 0, 75), Vector3(-75, 0, 75)])
	nm.add_polygon(PackedInt32Array([0, 1, 2, 3]))
	var region := NavigationRegion3D.new()
	region.navigation_mesh = nm
	_root.add_child(region)
	_player = CharacterBody3D.new()
	_player.position = Vector3(0, 0, 40)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 1.6, 0)
	_player.add_child(cam)
	_root.add_child(_player)
	_throwing = Throwing.new()
	_player.add_child(_throwing)
	_throwing.setup(_player, cam)
	await _frames(5)
	var map := _root.get_world_3d().navigation_map
	# until the walkable mesh answers (a busy machine syncs it late): a guard made before that snaps to the origin
	var n := 0
	while (NavigationServer3D.map_get_iteration_id(map) == 0 or NavigationServer3D.map_get_closest_point(map, Vector3(4, 0, 22)).distance_to(Vector3(4, 0, 22)) > 1.0) and n < 600:
		await physics_frame
		n += 1

func _dog_at(pos: Vector3) -> DogBrain:
	var def := {"id": "T", "variant": "suchar", "speed": 1.6, "runSpeed": 3.05, "start": 0,
		"route": [{"x": pos.x, "z": pos.z, "pause_s": 1000.0, "look_yaw": 0}]}
	var g := GuardPatrol.create(def, GameData.load_data("depot6/guards")["tuning"], true)
	_root.add_child(g)
	g.drive_enabled = false
	return DogBrain.attach(g)

func _run() -> void:
	_gs = root.get_node("GameState")
	await _build()
	Controls.register()
	_check(InputMap.has_action("sausage") and Controls.key_of("sausage") == KEY_G, "the sausage key should be G")
	_check(Controls.key_of("torch_drop") != Controls.key_of("sausage"), "putting the torch down shares the sausage key")
	var item: Dictionary = GameData.load_data("items")["ITEMS"]["sausage"]
	_check(float(item["weightKg"]) > 0.0, "a sausage weighs nothing")

	var dog := _dog_at(Vector3(4, 0, 22))
	var far := _dog_at(Vector3(-60, 0, -60))
	dog.set_physics_process(false)
	far.set_physics_process(false)
	_check(dog.guard.global_position.distance_to(Vector3(4, 0, 22)) < 1.0, "the test guard is not where it was put: %s" % dog.guard.global_position)
	await _frames(3)

	var thrown: Array = []
	_throwing.thrown.connect(func(s): thrown.append(s))
	# no sausage: nothing
	_gs.state["bag"].clear()
	_gs.bag_add("stone")
	Input.action_press("sausage")
	await _frames(12)
	_check(not _throwing.holding, "with no sausage the key should do nothing")
	Input.action_release("sausage")
	await _frames(3)
	_check(thrown.is_empty() and _gs.state["bag"] == ["stone"], "something was thrown with no sausage: %s" % str(_gs.state["bag"]))

	# two sausages: hold, let go
	_gs.bag_add("sausage")
	_gs.bag_add("sausage")
	Input.action_press("sausage")
	await _frames(36)
	_check(_throwing.holding and _throwing.kind == "sausage" and (_throwing.get("_sausage_hand") as Node3D).visible, "holding G should wind up with the sausage in the hand")
	_check(not (_throwing.get("_hand") as Node3D).visible, "a stone shows in the hand with the sausage")
	Input.action_release("sausage")
	await _frames(2)
	_check(thrown.size() == 1 and thrown[0] is ThrownSausage, "letting go should throw one sausage (%d)" % thrown.size())
	_check(_count() == 1 and (_gs.state["bag"] as Array).has("stone"), "one sausage should leave the bag: %s" % str(_gs.state["bag"]))
	_check(not (_throwing.get("_sausage_hand") as Node3D).visible, "the hand should be empty after the throw")
	if thrown.size() != 1:
		_finish()
		return
	var s := thrown[0] as ThrownSausage
	# the aimed point: straight ahead (-Z), as far as the time held says, from where it left the hand
	var c: Dictionary = GameData.load_data("throwing")["THROW"]
	var start: Vector3 = s.get_meta("start")
	var reach := s.velocity.length()
	var held := 36.0 / 60.0
	var aimed := start + Vector3(0, -start.y, -lerpf(float(c["minRange"]), float(c["maxRange"]), clampf(held / float(c["chargeSeconds"]), 0.0, 1.0)))
	for i in 400:
		await physics_frame
		if s.has_landed:
			break
	_check(s.has_landed, "the sausage never landed")
	var miss := _flat(s.land_pos, aimed)
	print("aimed %s landed %s miss %.2f m (launch %.1f m/s), noise %.2f" % [aimed, s.land_pos, miss, reach, s.land_level])
	_check(miss < 1.0, "landed %.2f m from the aimed point" % miss)
	_check(s.land_level > 0.0 and s.land_level < float(Throwing.impact_row(s.land_surface)["level"]), "a sausage should be quieter than a stone (%.2f)" % s.land_level)

	# the dog
	_check(dog.state == "sausage" and s.lured == dog, "the near dog should go for it (is %s)" % dog.state)
	_check(dog.lure_pos.distance_to(s.land_pos) < 0.01, "the dog's target should be the landing point")
	_check(far.state == "heel", "a dog 100 m off should not care (is %s)" % far.state)
	var dt := 1.0 / 60.0
	var t := 0.0
	while t < 8.0 and _flat(dog.global_position, s.land_pos) > 0.5:
		dog.tick(dt, [])
		t += dt
	print("dog reached the sausage in %.1f s, %.2f m from it, %.1f m from its guard" % [t, _flat(dog.global_position, s.land_pos), _flat(dog.global_position, dog.guard.global_position)])
	_check(_flat(dog.global_position, s.land_pos) <= 0.5, "the dog never got to the sausage (%s)" % dog.global_position)
	while dog.state == "sausage" and t < 30.0:
		dog.tick(dt, [])
		t += dt
	_check(absf(t - float(dog.cfg["sausageDistract"])) < 0.2, "it should be busy %.0f s, was %.1f" % [float(dog.cfg["sausageDistract"]), t])
	while dog.state == "return" and t < 45.0:
		dog.tick(dt, [])
		t += dt
	_check(dog.state == "heel" and _flat(dog.global_position, dog.guard.global_position) <= float(dog.cfg["leashMax"]) + 0.01,
		"it should come back to heel (%s, %.1f m off)" % [dog.state, _flat(dog.global_position, dog.guard.global_position)])
	_saves()
	_finish()

# The two sausages of a new game, and of an old save (once).
func _saves() -> void:
	_gs.reset_state()
	_check(_gs.count_item("sausage") == 2, "a new game's stash should hold 2 sausages, holds %d" % _gs.count_item("sausage"))
	_gs.add_item("medal")
	_gs.save_game()
	_gs.load_game()
	_check(_gs.count_item("sausage") == 2, "a new game loaded again holds %d sausages" % _gs.count_item("sausage"))
	_write_save({"version": 1, "money": 5, "inventory": [{"item": "medal", "count": 1}]})   # from before the sausage
	_check(_gs.load_game(), "the old save did not load")
	_check(_gs.count_item("sausage") == 2 and _gs.count_item("medal") == 1, "an old save should get 2 sausages, has %d" % _gs.count_item("sausage"))
	_gs.save_game()
	_gs.load_game()
	_check(_gs.count_item("sausage") == 2, "a second load added more: %d" % _gs.count_item("sausage"))
	_gs.remove_item("sausage", 2)
	_gs.save_game()
	_gs.load_game()
	_check(_gs.count_item("sausage") == 0, "eaten sausages came back: %d" % _gs.count_item("sausage"))
	DirAccess.remove_absolute("user://save.json")

func _write_save(data: Dictionary) -> void:
	var f := FileAccess.open("user://save.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(data))
	f.close()

func _finish() -> void:
	if _fails.is_empty():
		print("SAUSAGE OK")
		quit(0)
	else:
		for f in _fails:
			printerr("SAUSAGE FAIL: " + f)
		quit(1)
