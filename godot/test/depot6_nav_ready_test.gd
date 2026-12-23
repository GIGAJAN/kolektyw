# Headless test of depot 6 nav readiness (#1060, scripts/depot6/depot6_nav.gd, depot6_guards.gd).
#   godot --headless --path godot -s res://test/depot6_nav_ready_test.gd
# Depot 6 is loaded while the navigation map still has a big build to do (what a loaded computer does to it). Proves: the
# maps never update on a thread; `nav_ready` comes with a mesh the map answers for; on the frame the guards are reported
# spawned every guard has a route to a point of his beat. Prints "DEPOT6 NAV READY OK" (exit 0) or
# "DEPOT6 NAV READY FAIL: <reason>" (exit 1).
extends SceneTree

const TIMEOUT_MS := 120000
const GRID := 150  # polygons a side of the busy-making mesh, far from the depot

var _fails: Array[String] = []

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _grid() -> NavigationMesh:
	var nm := NavigationMesh.new()
	var v := PackedVector3Array()
	for z in GRID + 1:
		for x in GRID + 1:
			v.append(Vector3(1000 + x, 0, 1000 + z))
	nm.vertices = v
	for z in GRID:
		for x in GRID:
			var a := z * (GRID + 1) + x
			nm.add_polygon(PackedInt32Array([a, a + 1, a + GRID + 2, a + GRID + 1]))
	return nm

func _run() -> void:
	root.get_node("Places").set("autostart", false)
	await process_frame
	var busy := NavigationRegion3D.new()
	busy.navigation_mesh = _grid()
	root.add_child(busy)
	await physics_frame  # the map starts on it
	var map := root.get_world_3d().navigation_map
	_check(not NavigationServer3D.map_get_use_async_iterations(map), "the navigation map updates on a thread")
	var t0 := Time.get_ticks_msec()
	var s := (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(s)
	current_scene = s
	var nav: Depot6Nav = s.nav
	var guards := s.get_node_or_null("Guards") as Depot6Guards
	while (guards == null or not guards.done) and Time.get_ticks_msec() - t0 < TIMEOUT_MS:
		await physics_frame
		guards = s.get_node_or_null("Guards") as Depot6Guards
	var ms := Time.get_ticks_msec() - t0
	_check(guards != null and guards.done, "the guards were not reported spawned after %d ms" % ms)
	_check(nav.ready_ok, "nav_ready without a usable mesh")
	var routes := 0
	if guards != null:
		# Asked on the same frame: nothing may need more time after "ready".
		for g in guards.guards:
			var longest := 0
			for stop in g.route:
				var to: Vector3 = stop.pos
				var p := nav.path(g.global_position, to)
				if not p.is_empty() and Vector2(p[-1].x - to.x, p[-1].z - to.z).length() < 1.2:
					longest = maxi(longest, p.size())
			_check(longest >= 2, "guard %s has no route on the first ready frame" % g.name)
			routes += 1 if longest >= 2 else 0
		_check(not guards.guards.is_empty(), "no guards in depot 6")
	if _fails.is_empty():
		print("DEPOT6 NAV READY OK (ready after %d ms, bake %.0f ms, map sync %d frames, %d guards with routes)" % [ms, nav.bake_ms, nav.stats["sync_frames"], routes])
		quit(0)
	else:
		for f in _fails:
			printerr("DEPOT6 NAV READY FAIL: " + f)
		quit(1)
