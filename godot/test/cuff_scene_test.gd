# Headless test of the cuffing scene (#241 part 1, scripts/npc/cuff_scene.gd).
#   godot --headless --path godot -s res://test/cuff_scene_test.gd
# A guard 2 m from a fake player (with a Head/Camera3D like the real one). Stepped by hand: the scene must lock the player's
# input, turn the camera to the guard, walk him up to stopAt, call RaidRun.caught() exactly once and only after `total` seconds,
# and also work with no player at all. Prints "CUFF SCENE OK" (exit 0) or "CUFF SCENE FAIL: <reason>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")

class FakeRaid extends Node:
	var calls := 0
	var at := 0.0
	func caught() -> void:
		calls += 1

var _fails: Array[String] = []

func _initialize() -> void:
	_run()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _run() -> void:
	var k: Dictionary = GameData.load_data("cuffing")["CUFFING"]
	var total := float(k["total"])
	var world := Node3D.new()
	root.add_child(world)
	var nm := NavigationMesh.new()
	nm.vertices = PackedVector3Array([Vector3(-45, 0, -45), Vector3(45, 0, -45), Vector3(45, 0, 45), Vector3(-45, 0, 45)])
	nm.add_polygon(PackedInt32Array([0, 1, 2, 3]))
	var region := NavigationRegion3D.new()
	region.navigation_mesh = nm
	world.add_child(region)
	for i in 3:
		await physics_frame
	var n := 0
	while NavigationServer3D.map_get_iteration_id(world.get_world_3d().navigation_map) == 0 and n < 120:
		await physics_frame
		n += 1
	var cfg := GameData.load_data("depot6/guards")
	var def := {"id": "T", "variant": "suchar", "speed": 1.6, "runSpeed": 3.05, "start": 0, "route": [{"x": 0, "z": 0, "pause_s": 1000.0, "look_yaw": 0}]}
	var g := GuardPatrol.create(def, cfg["tuning"], true)
	world.add_child(g)
	g.drive_enabled = false
	var p := Node3D.new()
	p.add_to_group("player")
	var head := Node3D.new()
	head.name = "Head"
	p.add_child(head)
	var cam := Camera3D.new()
	cam.name = "Camera3D"
	head.add_child(cam)
	world.add_child(p)
	p.global_position = Vector3(0, 0, -2)   # he stands at the origin; you are 2 m in front of him (-Z)
	cam.global_basis = Basis.from_euler(Vector3(0, PI / 2.0, 0))   # looking along -X, away from him
	for i in 3:
		await physics_frame
	var scene := CuffScene.start(g, p, world)
	_check(not p.is_physics_processing() and not p.is_processing_input(), "player input should be locked at the start")
	var done := [0]
	scene.finished.connect(func(): done[0] += 1)
	var dt := 1.0 / 60.0
	var elapsed := 0.0
	var look_ok := false
	while elapsed < total + 1.0:
		scene.advance(dt)
		elapsed += dt
		if elapsed < total - 0.1:
			_check(done[0] == 0, "finished too early at %.2f s" % elapsed)
			_check(not p.is_physics_processing(), "input unlocked during the scene at %.2f s" % elapsed)
		if absf(elapsed - 1.5) < dt:
			var fwd := -cam.global_basis.z
			var to := (g.eye_position() - cam.global_position).normalized()
			look_ok = fwd.dot(to) > 0.98
			var dist := Vector2(g.global_position.x - p.global_position.x, g.global_position.z - p.global_position.z).length()
			_check(dist <= float(k["walk"]["stopAt"]) + 0.3, "at 1.5 s he should be near stopAt, is %.2f m away" % dist)
	_check(look_ok, "the camera should be looking at him by 1.5 s")
	_check(done[0] == 1, "finished fired %d times" % done[0])
	_check(scene.clicked, "the cuffs never clicked")
	var dist_end := Vector2(g.global_position.x - p.global_position.x, g.global_position.z - p.global_position.z).length()
	_check(absf(dist_end - float(k["walk"]["stopAt"])) < 0.05, "he should stop %.2f m from you, is %.2f" % [float(k["walk"]["stopAt"]), dist_end])
	_check(g.model.get_state() == "cuff", "he should end in the cuff pose")
	scene.queue_free()
	await process_frame
	_check(p.is_physics_processing() and p.is_processing_input(), "input should come back when the scene is removed")

	# No player at all: the clock alone runs and finishes at total.
	var s2 := CuffScene.start(g, null, world)
	var d2 := [0]
	s2.finished.connect(func(): d2[0] += 1)
	var t2 := 0.0
	while d2[0] == 0 and t2 < total + 2.0:
		s2.advance(dt)
		t2 += dt
	_check(d2[0] == 1 and absf(t2 - total) < 0.05, "no-player scene should finish at %.2f s, did at %.2f" % [total, t2])

	# The two rings cross each other: lying in one plane they would flicker there.
	var built := CuffScene.build_hands(true)
	var axes: Array = (built[1] as Node3D).get_children().filter(func(m: Node) -> bool: return (m as MeshInstance3D).mesh is TorusMesh).map(func(m: Node) -> Vector3: return (m as Node3D).basis.y)
	_check(axes.size() == 2 and (axes[0] as Vector3).angle_to(axes[1]) > 0.2, "the cuff rings lie in one plane")
	(built[0] as Node3D).free()

	if _fails.is_empty():
		print("CUFF SCENE OK (finished at %.2f s of %.1f)" % [t2, total])
		quit(0)
	else:
		for f in _fails:
			printerr("CUFF SCENE FAIL: " + f)
		quit(1)
