# Headless test of rubbing the cuffs through (#241 stage 2: scripts/cuffs_rub.gd, the edges of cuff_props.gd).
# Proves: (1) 12 on-beat presses open; (2) off-beat ones do nothing; (3) the same key twice takes one back; (4) a stroke is
# loud; (5) a guard hears it, not during the peace; (6) depot 6: the 4 edges stand on free ground and refuse free hands;
# (7) walking forward stops and the progress is lost.
#   godot --headless --path godot -s res://test/cuffs_rub_test.gd
# Prints "CUFFS RUB OK" (exit 0) or "CUFFS RUB FAIL: <reason>" (exit 1).
extends SceneTree

const RubScript := preload("res://scripts/cuffs_rub.gd")
const GameData := preload("res://scripts/game_data.gd")
const CuffPropsScript := preload("res://scripts/cuff_props.gd")

# Counts what reaches the guard: the real brain under it, asked through hear_point.
class Ears extends GuardBrain:
	var calls := 0
	var heard := 0
	func hear_point(pos: Vector3, loudness: float, source := Vector3.INF) -> bool:
		calls += 1
		var got := super.hear_point(pos, loudness, source)
		if got:
			heard += 1
		return got

var _fails: Array[String] = []

func _initialize() -> void:
	load("res://scripts/depot6/depot6_guards.gd").set("roll_places", false)  # walks laid out with the guards on their own beats (#1117)
	_run()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _finish() -> void:
	if _fails.is_empty():
		print("CUFFS RUB OK")
		quit(0)
	else:
		for f in _fails:
			printerr("CUFFS RUB FAIL: " + f)
		quit(1)

func _new_rub() -> Node:
	var r: Node = RubScript.new()
	root.add_child(r)
	r.set_process(false)
	return r

# Runs on until the marker is at `at` (0..1) of the next beat.
func _to(r: Node, at: float) -> void:
	var b: float = r.call("beat")
	var t := (floorf(r.get("time") / b) + at) * b
	if t <= r.get("time") + 0.001:
		t += b
	r.call("step", t - r.get("time"))

func _run() -> void:
	await process_frame
	DirAccess.remove_absolute("user://save.json")
	root.get_node("Places").set("autostart", false)
	root.get_node("GameState").reset_state()
	_case_logic()
	await _case_world()
	await _case_depot6()
	_finish()

func _case_logic() -> void:
	var r := _new_rub()
	var opened := [0]
	r.connect("opened", func(): opened[0] += 1)
	for i in 12:
		_to(r, 0.5)
		r.call("press", -1 if i % 2 == 0 else 1)
	_check(opened[0] == 1 and r.get("progress") == 12, "(1) 12 on-beat presses should open, progress %d" % r.get("progress"))
	print("CUFFS RUB case 1: 12 on-beat presses, progress %d, opened after %.2f s" % [r.get("progress"), r.get("time")])
	r.free()
	r = _new_rub()
	for i in 12:
		_to(r, 0.05)
		r.call("press", -1 if i % 2 == 0 else 1)
	_check(r.get("progress") == 0 and not r.get("done"), "(2) off-beat presses must not count, progress %d" % r.get("progress"))
	print("CUFFS RUB case 2: 12 off-beat presses, progress %d" % r.get("progress"))
	for i in 3:
		_to(r, 0.5)
		r.call("press", -1 if i % 2 == 0 else 1)
	var before: int = r.get("progress")
	var side: int = r.get("last_side")
	_to(r, 0.5)
	r.call("press", side)
	_check(r.get("progress") == before - 1, "(3) the same key twice should take one back: %d -> %d" % [before, r.get("progress")])
	print("CUFFS RUB case 3: same key twice, progress %d -> %d" % [before, r.get("progress")])
	before = r.get("progress")
	_to(r, 0.45)
	r.call("press", -side)
	r.call("press", side)   # a second stroke in the same window does not count
	_check(r.get("progress") == before, "(3) two strokes in one window: %d -> %d" % [before, r.get("progress")])
	r.free()

func _frames(n: int) -> void:
	for i in n:
		await physics_frame

# ---- 4, 5, 7: the player, a guard 15 m away, one edge -------------------------------------------------------------

func _case_world() -> void:
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	var floor_body := StaticBody3D.new()
	var fs := CollisionShape3D.new()
	var fb := BoxShape3D.new()
	fb.size = Vector3(100, 1, 100)
	fs.shape = fb
	floor_body.position = Vector3(0, -0.5, 0)
	floor_body.add_child(fs)
	world.add_child(floor_body)
	var nm := NavigationMesh.new()
	nm.vertices = PackedVector3Array([Vector3(-45, 0, -45), Vector3(45, 0, -45), Vector3(45, 0, 45), Vector3(-45, 0, 45)])
	nm.add_polygon(PackedInt32Array([0, 1, 2, 3]))
	var region := NavigationRegion3D.new()
	region.navigation_mesh = nm
	world.add_child(region)
	var waited := 0
	while NavigationServer3D.map_get_iteration_id(world.get_world_3d().navigation_map) == 0 and waited < 120:
		await physics_frame
		waited += 1
	var player := (load("res://scenes/player.tscn") as PackedScene).instantiate() as CharacterBody3D
	world.add_child(player)
	var cuffs: Node = player.get_node("Cuffs")
	var props: Node3D = CuffPropsScript.new()
	props.set("place_id", "test")
	props.set("data", {"edges": [[0, 0, -1.3]]})
	world.add_child(props)
	var tuning: Dictionary = GameData.load_data("depot6/guards")["tuning"]
	var def := {"id": "T", "variant": "suchar", "speed": 1.6, "runSpeed": 3.05, "start": 0, "route": [{"x": 0, "z": -16.3, "pause_s": 1000.0, "look_yaw": 180}]}
	var guard := GuardPatrol.create(def, tuning, true)
	world.add_child(guard)
	guard.drive_enabled = false
	var brain := Ears.new()
	brain.name = "Brain"
	brain.guard = guard
	guard.add_child(brain)
	brain.set_physics_process(false)
	brain.cfg["arrivalGrace"] = 0.0
	await _frames(10)
	guard.global_position = Vector3(0, 0, -16.3)
	cuffs.call("put_on")
	await process_frame
	await process_frame
	var edge := props.call("edge_node", 0) as Node3D
	var spot := edge.get_node("Spot") as Interactable
	_check(spot.enabled, "(4) the edge should be usable in cuffs")
	spot.used.emit()
	var rub: Node = cuffs.get("rubbing")
	_check(rub != null, "(4) E on the edge should start rubbing")
	if rub == null:
		return
	rub.set_process(false)
	_check(not cuffs.call("may_use", spot), "(4) while rubbing nothing else may be used")
	_to(rub, 0.5)
	rub.call("press", -1)
	await process_frame
	await process_frame
	var noise: float = player.get("stealth_noise")
	_check(noise >= 0.8 - 0.001, "(4) one stroke: noise %.2f, expected at least 0.8" % noise)
	print("CUFFS RUB case 4: after one stroke the noise level is %.2f" % noise)
	var dist := guard.global_position.distance_to(edge.global_position)
	_check(brain.calls == 1 and brain.heard == 1, "(5) a guard %.1f m away should hear it: asked %d, heard %d" % [dist, brain.calls, brain.heard])
	print("CUFFS RUB case 5: guard %.1f m away, hear_point asked %d, heard %d" % [dist, brain.calls, brain.heard])
	brain._go_back(false)
	GuardBrain.grant_peace(self, player, 30.0)
	_to(rub, 0.5)
	rub.call("press", 1)
	_check(brain.calls == 1 and rub.get("progress") == 2, "(5) during the peace the guard must not be told: asked %d" % brain.calls)
	print("CUFFS RUB case 5: during the peace hear_point asked %d more times" % (brain.calls - 1))
	# the keys are the strokes, not steps; E pressed and released stops
	var from := player.global_position
	Input.action_press("move_left")
	await _frames(20)
	Input.action_release("move_left")
	_check(player.global_position.distance_to(from) < 0.02, "(7) A moved the player %.2f m while rubbing" % player.global_position.distance_to(from))
	var e := InputEventKey.new()
	e.physical_keycode = preload("res://scripts/controls.gd").key_of("interact") as Key
	e.pressed = true
	rub.call("_input", e)
	_check(cuffs.get("rubbing") == rub, "(7) E going down should not stop yet")
	e = e.duplicate()
	e.pressed = false
	rub.call("_input", e)
	_check(cuffs.get("rubbing") == null and cuffs.get("cuffed"), "(7) E again should stop")
	await _frames(2)
	cuffs.call("start_rub", edge)
	rub = cuffs.get("rubbing")
	rub.set_process(false)
	for i in 3:
		_to(rub, 0.5)
		rub.call("press", -1 if i % 2 == 0 else 1)
	var had: int = rub.get("progress")
	Input.action_press("move_forward")
	rub.call("_process", 0.016)
	Input.action_release("move_forward")
	_check(cuffs.get("rubbing") == null and cuffs.get("cuffed") and had == 3 and rub.get("progress") == 0,
		"(7) walking forward should stop and lose the progress (%d -> %d)" % [had, rub.get("progress")])
	print("CUFFS RUB case 7: walked forward, progress %d -> %d, still cuffed" % [had, rub.get("progress")])
	await _frames(2)
	cuffs.call("start_rub", edge)
	rub = cuffs.get("rubbing")
	rub.set_process(false)
	for i in 12:
		_to(rub, 0.5)
		rub.call("press", -1 if i % 2 == 0 else 1)
	_check(not cuffs.get("cuffed") and player.get("hands_free") and cuffs.get("rubbing") == null, "(1) 12 strokes should take the cuffs off")
	print("CUFFS RUB case 1: in the world, after 12 strokes cuffed == %s" % str(cuffs.get("cuffed")))
	await _frames(2)
	_check(not spot.enabled, "(6) free hands must not use the edge")
	world.queue_free()
	await _frames(3)

# ---- 6: depot 6 -------------------------------------------------------------------------------------------------

func _case_depot6() -> void:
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
	var props := s.get_node("CuffProps") as Node3D
	var edges: Array = GameData.load_data("cuffing")["PLACES"]["depot6"]["edges"]
	_check(edges.size() == 4, "(6) expected 4 edges, got %d" % edges.size())
	var space := (s as Node3D).get_world_3d().direct_space_state
	var map := (s as Node3D).get_world_3d().navigation_map
	var start := (s.get_node("Spawn") as Node3D).global_position
	var own: Array[RID] = [(s.get_node("Player") as CollisionObject3D).get_rid()]
	for b in props.find_children("*", "StaticBody3D", true, false):
		own.append((b as StaticBody3D).get_rid())
	for i in edges.size():
		var a: Array = edges[i]
		var at := Vector3(a[0], a[1], a[2])
		_check((props.call("edge_node", i) as Node3D).global_position.is_equal_approx(at), "(6) edge %d is not built at %s" % [i, str(at)])
		var down := PhysicsRayQueryParameters3D.create(at + Vector3(0, 0.6, 0), at - Vector3(0, 0.6, 0), 1)
		down.exclude = own
		var hit := space.intersect_ray(down)
		_check(not hit.is_empty() and absf((hit["position"] as Vector3).y - at.y) < 0.12, "(6) %s is not on the floor" % str(at))
		var box := BoxShape3D.new()
		box.size = Vector3(0.6, 0.5, 0.6)
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = box
		q.transform = Transform3D(Basis.IDENTITY, at + Vector3(0, 0.38, 0))
		q.collision_mask = 1
		q.exclude = own
		var walls := space.intersect_shape(q, 4)
		_check(walls.is_empty(), "(6) %s is inside something: %s" % [str(at), str(walls.map(func(h): return (h["collider"] as Node).get_path()))])
		# nothing low overhead (a gallery, a floor); up to 9 m only: one edge stands in the workshops, whose roof at +10 is solid
		var sky := PhysicsRayQueryParameters3D.create(at + Vector3(0, 1.0, 0), at + Vector3(0, 9.0, 0), 1)
		sky.exclude = own
		var roof := space.intersect_ray(sky)
		_check(roof.is_empty(), "(6) %s has something low above it: %s %s" % [str(at), str(roof.get("position")), "" if roof.is_empty() else str((roof["collider"] as Node).get_path())])
		var path := Depot6Nav.path_on(map, start, at)  # as the guards search: map_get_path gives up after 4096 polygons
		var gap := INF if path.is_empty() else Vector2(path[-1].x - at.x, path[-1].z - at.z).length()
		_check(gap <= 1.2, "(6) %s cannot be walked to (path ends %.1f m short)" % [str(at), gap])
		print("CUFFS RUB case 6: edge %s, path ends %.2f m from it, usable free-handed %s" % [str(a), gap, str((props.call("edge_node", i).get_node("Spot") as Interactable).enabled)])
		_check(not (props.call("edge_node", i).get_node("Spot") as Interactable).enabled, "(6) not cuffed: the edge should be refused")
