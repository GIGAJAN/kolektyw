# Headless test of the old water works outside the fence (#1125, scripts/depot6/depot6_water_station.gd, data/depot6/water_station.json):
#  - it stands outside the works fence and inside the map; the ways to the basins, into the hall and the laboratory are free;
#  - he walks over the footbridge; whoever falls in stands in water (loud steps) in every basin and can walk out again;
#  - the gantry by the filters is reached by its stairs; filters, tank and pipes are solid; the nav mesh leads to the door;
#  - no lights. The valve, the draining and the loot on the floors: depot6_water_valve_test.gd.
#   godot --headless --path godot --fixed-fps 60 -s res://test/depot6_water_station_test.gd
# Prints "DEPOT6 WATER STATION OK" (exit 0) or "DEPOT6 WATER STATION FAIL: <reason>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const STAND := 1.82

var _fails: Array[String] = []
var _map: Node3D
var _player: CharacterBody3D
var _space: PhysicsDirectSpaceState3D

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run.call_deferred()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _ticks(n: int) -> void:
	for i in n:
		await physics_frame

func _room(p: Vector3) -> bool:
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = STAND
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.transform = Transform3D(Basis.IDENTITY, p + Vector3(0, STAND * 0.5 + 0.03, 0))
	q.exclude = [_player.get_rid()]
	return _space.intersect_shape(q, WorldLayers.BODY).is_empty()

func _lane(a: Vector2, b: Vector2, y: float, what: String) -> void:
	for i in 41:
		var p := a.lerp(b, i / 40.0)
		_check(_room(Vector3(p.x, y, p.y)), "%s is blocked at %s" % [what, p])

func _solid(p: Vector3, what: String) -> void:
	var q := PhysicsPointQueryParameters3D.new()
	q.position = p
	_check(not _space.intersect_point(q, 1).is_empty(), "the %s is not solid" % what)

func _put(p: Vector3) -> void:
	_player.global_position = p
	_player.velocity = Vector3.ZERO
	await _ticks(60)

func _walk(points: Array) -> Vector3:
	for to: Vector2 in points:
		for i in 500:
			var d := to - Vector2(_player.global_position.x, _player.global_position.z)
			if d.length() < 0.12:
				break
			_player.rotation.y = atan2(-d.x, -d.y)
			Input.action_press("move_forward")
			await physics_frame
		Input.action_release("move_forward")
	await _ticks(10)
	return _player.global_position

# The chain-link fence: the gate and the torn stretch are open, the rest stops a body and a throw on every side, but not a look.
func _fence() -> void:
	_lane(Vector2(91.25, 131.5), Vector2(91.25, 137), 0.08, "the hole in the fence")
	for q: Array in [[37.5, 146, 1, 0], [37.5, 135.5, 1, 0], [70, 154, 0, 1], [97.5, 144, 1, 0], [60, 134, 0, 1], [94, 134, 0, 1]]:
		var at := Vector3(q[0], 1.2, q[1])
		var side := Vector3(q[2], 0, q[3]) * 0.5
		_check(not _room(Vector3(at.x, 0.05, at.z)), "one walks through the fence at %s" % at)
		_check(_space.intersect_ray(PhysicsRayQueryParameters3D.create(at - side, at + side, WorldLayers.SOLID)).is_empty(), "the mesh at %s hides you" % at)
		_check(not _space.intersect_ray(PhysicsRayQueryParameters3D.create(at - side, at + side, WorldLayers.BODY)).is_empty(), "a stone flies through the mesh at %s" % at)
	await _put(Vector3(70, 0.1, 135.5))
	_player.rotation.y = PI   # looking and walking north first, then south against the mesh
	var p := await _walk([Vector2(70, 132)])
	_check(p.z > 134.2, "he walked through the fence to %s" % p)

func _run() -> void:
	load("res://scripts/depot6/depot6_guards.gd").set("roll_places", false)
	_map = (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(_map)
	await _ticks(3)
	_player = _map.get_node("Player") as CharacterBody3D
	_space = root.get_world_3d().direct_space_state
	var d := GameData.load_data("depot6/water_station")
	var works := Rect2(-98, 12.8, 125, 142.2)
	for it: Dictionary in GameData.load_data("depot6/buildings")["ITEMS"]:
		if it["id"] in ["suw", "osadniki"]:
			var r := Rect2(it["rect"]["x0"], it["rect"]["z0"], it["rect"]["x1"] - it["rect"]["x0"], it["rect"]["z1"] - it["rect"]["z0"])
			_check(not works.intersects(r) and Rect2(-100, -40, 200, 196).encloses(r), "%s is not outside the works and on the map" % it["id"])
	_lane(Vector2(31.5, 139), Vector2(65.5, 139), 0.08, "the track from the road")
	_lane(Vector2(65.5, 141.5), Vector2(69, 141.5), 0.1, "the gate of the hall")
	_lane(Vector2(69, 141.5), Vector2(84, 141.5), 0.1, "the way along the pumps")
	_lane(Vector2(83.9, 142.55), Vector2(88, 142.55), 0.1, "the door of the laboratory")
	for at: Vector2 in [Vector2(82.6, 138), Vector2(88, 147)]:  # leaves you open with E
		_check(_map.swing_doors.doors.any(func(o: Object) -> bool: return Vector2(o.global_position.x, o.global_position.z).distance_to(at) < 1.5), "no door at %s" % at)
	_lane(Vector2(82.6, 141.5), Vector2(82.6, 139), 0.1, "the way to the south door")
	_lane(Vector2(88, 142.55), Vector2(88, 146), 0.1, "the way to the laboratory's back door")
	for q: Array in [[74.0, 2.0, 146.7, "filter"], [93.4, 2.0, 151.3, "tank"], [62.0, 0.5, 148.0, "main"], [38.0, 0.5, 151.2, "pipe to the works"], [63.6, 1.0, 148.0, "valve"]]:
		_solid(Vector3(q[0], q[1], q[2]), q[3])
	_solid(Vector3(88, 3.5, 143.5), "ceiling of the laboratory")
	var old: Dictionary = (_map.cells.zone_of("suw") as Depot6Zone).merge._b.get("js:js_silicate", {"v": []})
	_check(old["v"].is_empty(), "the wall of the laboratory has the old painted brick, not the photo brick of the hall")
	_check(not WallPhoto.walls.any(func(w: Dictionary) -> bool: return w["id"] == "suw" and w["side"] == "E" and not (w["gaps"] as Array).is_empty() and float(w["c"]) < 90.0), "a window hangs in the doorway of the laboratory")
	await _fence()
	await _put(Vector3(38.6, 0.1, 147.7))
	var over := await _walk([Vector2(59.0, 147.7)])
	_check(over.y > 0.75 and over.x > 58.7, "the walk over the footbridge ended at %s" % over)
	var ways := [[Vector2(43.5, 146), Vector2(41.1, 145.6), Vector2(41.1, 143.2)], [Vector2(50, 146), Vector2(47.6, 145.6), Vector2(47.6, 143.2)], [Vector2(56, 146), Vector2(58.9, 145.6), Vector2(58.9, 143.2)],
		[Vector2(43.5, 149.4), Vector2(41.1, 149.8), Vector2(41.1, 152.3)], [Vector2(50, 149.4), Vector2(47.6, 149.8), Vector2(47.6, 152.3)], [Vector2(56, 149.4), Vector2(58.9, 149.8), Vector2(58.9, 152.3)]]
	for w: Array in ways:
		await _put(Vector3(w[0].x, 0.8, w[0].y))
		_check(absf(_player.global_position.y - float(d["basins"]["floor"])) < 0.08, "who falls in stands at %.2f" % _player.global_position.y)
		var st := _player.find_child("*Stealth*", true, false)
		if st == null:
			for n in _player.find_children("*", "", true, false):
				if n.get("surface") is String:
					st = n
		_check(st != null and st.get("surface") == "water", "no water under his feet but %s" % [st.get("surface") if st != null else "nothing"])
		var out := await _walk(w.slice(1))
		_check(out.y > 0.5, "he cannot get out of the basin at %s: %s" % [w[0], out])
	await _put(Vector3(83.9, 0.1, 144.5))
	var up := await _walk([Vector2(70, 144.5)])
	_check(absf(up.y - 2.8) < 0.1 and up.x < 70.4, "the walk up the gantry ended at %s" % up)
	var nav: Depot6Nav = _map.nav
	var t0 := Time.get_ticks_msec()
	while not nav.ready_ok and Time.get_ticks_msec() - t0 < 60000:
		await physics_frame
	for to: Vector3 in [Vector3(69, 0.1, 141.5), Vector3(44, -0.6, 146), Vector3(50.5, -0.6, 149.6)]:
		var p := nav.path(Vector3(31.5, 0, 33), to)
		_check(p.size() > 1 and p[p.size() - 1].distance_to(to) < 0.8, "guards do not reach %s" % to)
	_check(_map.zone_nodes["water"].find_children("*", "Light3D", true, false).is_empty(), "a light burns in the water works")
	for f in _fails:
		print("DEPOT6 WATER STATION FAIL: " + f)
	if _fails.is_empty():
		print("DEPOT6 WATER STATION OK")
	quit(0 if _fails.is_empty() else 1)
