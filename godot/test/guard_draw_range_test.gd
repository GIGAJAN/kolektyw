# Headless test of the guards' and dogs' draw range (#594): set_draw_range on the models, and the depot 6 spawner applying it.
#   godot --headless --path godot -s res://test/guard_draw_range_test.gd
# Prints "GUARD DRAW RANGE OK" (exit 0) or "GUARD DRAW RANGE FAIL: <reason>" (exit 1). That the meshes really stop being drawn
# needs a window: tools/guard_frame_time.gd.
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const GUARD_SCENE := preload("res://scenes/npc/railway_guard.tscn")
const TIMEOUT_MS := 40000

var _fails: Array[String] = []

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

# Every mesh under `node` must have exactly this range and margin.
func _check_meshes(node: Node, end: float, margin: float, label: String) -> void:
	var meshes := node.find_children("*", "MeshInstance3D", true, false)
	_check(meshes.size() >= 8 or node is MeshInstance3D, "%s: only %d meshes" % [label, meshes.size()])
	var bad := 0
	for n in meshes:
		var mi := n as MeshInstance3D
		if not is_equal_approx(mi.visibility_range_end, end) or not is_equal_approx(mi.visibility_range_end_margin, margin):
			bad += 1
	_check(bad == 0, "%s: %d of %d meshes do not have range %.0f + %.0f" % [label, bad, meshes.size(), end, margin])

func _beam(g: RailwayGuard) -> SpotLight3D:
	return g.find_children("*", "SpotLight3D", true, false)[0] as SpotLight3D

func _check_beam(g: RailwayGuard, on: bool, end: float, margin: float, label: String) -> void:
	var b := _beam(g)
	_check(b.distance_fade_enabled == on, "%s: beam distance fade is %s" % [label, b.distance_fade_enabled])
	if on:
		_check(is_equal_approx(b.distance_fade_begin, end) and is_equal_approx(b.distance_fade_length, margin),
			"%s: beam fades %.0f + %.0f" % [label, b.distance_fade_begin, b.distance_fade_length])

func _run() -> void:
	await process_frame   # nodes added from _initialize() get _ready() only once the tree runs
	# 1. the models alone
	var plain := GUARD_SCENE.instantiate() as RailwayGuard
	root.add_child(plain)
	_check_meshes(plain, 0.0, 0.0, "guard without the call")
	_check_beam(plain, false, 0.0, 0.0, "guard without the call")
	var g := GUARD_SCENE.instantiate() as RailwayGuard
	root.add_child(g)
	g.set_draw_range(60.0, 5.0)
	_check_meshes(g, 60.0, 5.0, "guard")
	_check_beam(g, true, 60.0, 5.0, "guard")
	g.build("suchar")
	_check_meshes(g, 60.0, 5.0, "rebuilt guard")
	_check_beam(g, true, 60.0, 5.0, "rebuilt guard")
	var early := DogModel.new()
	early.set_draw_range(60.0, 5.0)   # before it is built
	root.add_child(early)
	_check_meshes(early, 60.0, 5.0, "dog set before it was built")
	var dog := DogModel.new()
	root.add_child(dog)
	_check_meshes(dog, 0.0, 0.0, "dog without the call")
	dog.set_draw_range(60.0, 5.0)
	_check_meshes(dog, 60.0, 5.0, "dog")
	for n in [plain, g, early, dog]:
		n.queue_free()
	# 2. depot 6: the spawner passes the map's streaming numbers, and a guard far past them goes on patrolling
	var streaming: Dictionary = GameData.load_data("depot6/shells")["streaming"]
	var end := float(streaming["range"])
	var margin := float(streaming["margin"])
	Depot6Guards.dog_chance_override = 1.0
	var b := (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(b)
	var t0 := Time.get_ticks_msec()
	while not b.guards.done and Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		await physics_frame
	var guards: Array = b.guards.guards
	var with_dog: int = (GameData.load_data("depot6/guards")["guards"] as Array).filter(func(d: Dictionary) -> bool: return d.get("dog", true)).size()
	_check(not guards.is_empty() and b.guards.dogs.size() == with_dog, "%d guards, %d dogs spawned" % [guards.size(), b.guards.dogs.size()])
	if guards.is_empty():
		_finish()
		return
	for pg in guards:
		_check_meshes(pg.model, end, margin, pg.name)
		_check_beam(pg.model, true, end, margin, pg.name)
	for d in b.guards.dogs:
		_check_meshes(d, end, margin, "dog of %s (model and lead)" % d.guard.name)
	var guard: GuardPatrol = guards[0]
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.make_current()
	cam.global_position = guard.global_position + Vector3(100.0, 1.6, 0.0)
	var from := guard.global_position
	for i in 420:   # 7 s: longer than any pause on his route
		await physics_frame
	var moved := from.distance_to(guard.global_position)
	print("guard %s, %.0f m from the camera, moved %.1f m, state %s" % [guard.guard_id, cam.global_position.distance_to(guard.global_position), moved, guard.get_state()])
	_check(moved > 0.5, "a guard past the draw range did not move (%.2f m)" % moved)
	_check(guard.model.get_state() != "", "no model state")
	guard.model.set_torch(false)
	_check(not guard.model.is_torch_on() and not _beam(guard.model).visible, "set_torch(false) does nothing")
	guard.model.set_torch(true)
	_check(guard.model.is_torch_on() and _beam(guard.model).visible, "set_torch(true) does nothing")
	_finish()

func _finish() -> void:
	if _fails.is_empty():
		print("GUARD DRAW RANGE OK")
		quit(0)
	else:
		for f in _fails:
			printerr("GUARD DRAW RANGE FAIL: " + f)
		quit(1)
