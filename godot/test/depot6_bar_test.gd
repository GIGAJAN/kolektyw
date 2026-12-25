# The station bar in depot 6 (#1123): it stands on its plot with the door to the road, nothing of the depot sticks into it, its door belongs to the depot's
# doors (net play, guards), the real player walks in to the counter and out and round the house, guards find a way round it and through its door, its lamps
# make you visible, and the air of the room stays in the room. The look itself: bar_sample_test.gd, bar_outside_sample_test.gd.
#   godot --headless --path godot --fixed-fps 60 -s res://test/depot6_bar_test.gd        prints "DEPOT6 BAR OK"
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const BarHouse := preload("res://scripts/bar/bar_house.gd")
const STEP := 3.0  # metres a second
const DOOR_X := -16.65

var _bad := 0
var _depot: Node3D
var _bar: BarHouse
var _player: CharacterBody3D

func _initialize() -> void:
	load("res://scripts/depot6/depot6_guards.gd").set("roll_places", false)
	DirAccess.remove_absolute("user://save.json")
	(GameData.load_data("depot6/guards") as Dictionary)["count"] = 0  # nobody comes for the player of this test
	_run()

func _check(ok: bool, what: String) -> void:
	if not ok:
		_bad += 1
		print("FAIL: ", what)

func _ticks(n: int) -> void:
	for i in n:
		await physics_frame

func _run() -> void:
	await process_frame
	root.get_node("Places").set("autostart", false)
	_depot = (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(_depot)
	current_scene = _depot
	_player = _depot.get_node("Player") as CharacterBody3D
	_bar = _depot.get("bar")
	await _ticks(5)
	_placed()
	_empty()
	await _walk()
	await _light()
	await _paths()
	_leave()
	print("DEPOT6 BAR OK" if _bad == 0 else "DEPOT6 BAR FAILED: %d" % _bad)
	quit(0 if _bad == 0 else 1)

# The outline in buildings.json is the house's; the front looks at the road; the samples are off the F9 list.
func _placed() -> void:
	var item: Dictionary = (GameData.load_data("depot6/buildings")["ITEMS"] as Array).filter(func(i: Dictionary) -> bool: return i["id"] == "bar")[0]
	var w: Dictionary = GameData.load_data("bar/outside")["walls"]
	var a := _bar.to_global(Vector3(w["x"][0], 0, w["z"][0]))
	var b := _bar.to_global(Vector3(w["x"][1], 0, w["z"][1]))
	var r: Dictionary = item["rect"]
	_check(Vector2(minf(a.x, b.x), minf(a.z, b.z)).is_equal_approx(Vector2(r["x0"], r["z0"])) and Vector2(maxf(a.x, b.x), maxf(a.z, b.z)).is_equal_approx(Vector2(r["x1"], r["z1"])),
		"the house stands at %s, %s, buildings.json says %s" % [a, b, r])
	var door := _bar.door
	_check(door != null and door.middle().distance_to(Vector3(DOOR_X, 0, -19.76)) < 0.02, "the door is at %s" % (door.middle() if door != null else null))
	var doors: Depot6Doors = _depot.get("swing_doors")
	_check(doors.doors.back() == door and not door.is_open(), "the front door is not the last of the depot's doors, shut")
	for s: Dictionary in GameData.load_data("samples")["samples"]:
		_check(not String(s["id"]).begins_with("bar"), "the sample %s is still under F9" % s["id"])
	for n in _bar.get_node("Outside").get_children():
		_check(not String(n.name).begins_with("OutGround") and not String(n.name).begins_with("OutEdge"), "the sample's own yard is here: %s" % n.name)
	var shadows := _bar.find_children("*", "Light3D", true, false).filter(func(l: Light3D) -> bool: return l.shadow_enabled)
	_check(shadows.size() == 3, "%d lamps with a shadow" % shadows.size())

# No tree, bush, stone or wall of the depot inside the house, in the gap to the station or on the way from the road; nothing drawn on the floor.
func _empty() -> void:
	var space := _depot.get_world_3d().direct_space_state
	for area: Array in [[-23.4, -14.0, -19.9, -13.0], [-13.9, -12.6, -21.5, -12.0], [-18.0, -15.3, -22.0, -20.0]]:
		var box := BoxShape3D.new()
		box.size = Vector3(area[1] - area[0], 2.2, area[3] - area[2])
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = box
		q.transform.origin = Vector3((area[0] + area[1]) * 0.5, 1.3, (area[2] + area[3]) * 0.5)
		for hit: Dictionary in space.intersect_shape(q, 64):
			_check(_bar.is_ancestor_of(hit["collider"]), "%s of the depot stands in %s" % [(hit["collider"] as Node).get_path(), area])
	for x: float in [-22.5, -19.0, -16.65, -14.5]:
		for z: float in [-19.3, -16.5, -13.5]:
			var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, 0.05, z), Vector3(x, -1.0, z)))
			_check(not down.is_empty() and absf((down["position"] as Vector3).y) < 0.005 and _bar.is_ancestor_of(down["collider"]), "no floor of the bar at %.1f, %.1f" % [x, z])

# With the real player body, straight from point to point; false = something stopped him.
func _go(way: Array) -> bool:
	_player.set_physics_process(false)
	for to: Vector2 in way:
		var left := 12.0
		while left > 0.0:
			var off := to - Vector2(_player.global_position.x, _player.global_position.z)
			if off.length() < 0.08:
				break
			var v := off.normalized() * minf(STEP, off.length() * 60.0)
			_player.velocity = Vector3(v.x, -1.0, v.y)
			_player.move_and_slide()
			left -= 1.0 / 60.0
			await physics_frame
		if left <= 0.0 or absf(_player.global_position.y) > 0.12:
			print("stopped at %s on the way to %s" % [_player.global_position, to])
			return false
	return true

func _walk() -> void:
	var door := _bar.door
	var env := (_depot.get_node("WorldEnvironment") as WorldEnvironment).environment
	var night := env.fog_depth_end
	_player.global_position = Vector3(-18.0, 0.1, -24.5)
	await _ticks(2)
	_check(await _go([Vector2(DOOR_X, -21.5), Vector2(DOOR_X, -20.75)]), "no way from the road to the door")
	_check(_player.test_move(_player.global_transform, Vector3(0, 0, 1.2)), "walked through the shut door")
	door.asked.emit(door)  # what E does
	await _ticks(90)
	_check(door.want == 1 and door.is_still() and (door.get_node("Pivot") as Node3D).global_basis.x.dot(Vector3.BACK) > 0.95, "the door does not open inwards")
	_check(await _go([Vector2(-16.7, -19.1), Vector2(-16.8, -16.3), Vector2(-19.65, -16.3), Vector2(-21.2, -16.1), Vector2(-21.2, -15.15)]), "no way in to the counter")
	await _ticks(2)
	_check(env.fog_depth_end < 20.0, "the room has the night's fog")
	_check(await _go([Vector2(-21.2, -16.1), Vector2(-19.65, -16.3), Vector2(-16.8, -16.3), Vector2(-16.7, -19.1), Vector2(DOOR_X, -21.3)]), "no way out again")
	await _ticks(2)
	_check(is_equal_approx(env.fog_depth_end, night), "the room's fog follows you out: %.1f" % env.fog_depth_end)
	door.asked.emit(door)
	await _ticks(90)
	_check(not door.is_open(), "the door does not shut")
	_check(await _go([Vector2(-13.25, -21.0), Vector2(-13.25, -11.8), Vector2(-24.4, -11.8), Vector2(-24.4, -21.3), Vector2(DOOR_X, -21.3)]), "no way round the house, past the station")
	_player.set_physics_process(true)

# Under the bulb you are seen, behind the bar you are not.
func _light() -> void:
	var seen := []
	for at: Vector3 in [Vector3(-20.5, 0.05, -15.2), Vector3(-17.0, 0.05, -16.6), Vector3(-19.0, 0.05, -11.8)]:
		_player.global_position = at
		_player.velocity = Vector3.ZERO
		await _ticks(40)
		seen.append(float((_player.get("stealth") as Node).get("ambient")))
	print("light at the counter, by the tables, behind the bar: %s" % [seen])
	_check(seen[0] > seen[2] + 0.1 and seen[1] > seen[2] + 0.1, "the lamps do not show you")

# The guards' walkable mesh: in through the doorway to the counter; past the house without cutting through it.
func _paths() -> void:
	var nav: Depot6Nav = _depot.get("nav")
	if not nav.ready_ok:
		await nav.nav_ready
	var way := nav.path(Vector3(-22.5, 0, -24.5), Vector3(-21.2, 0, -15.3))
	_check(way.size() > 1 and way[way.size() - 1].distance_to(Vector3(-21.2, 0, -15.3)) < 0.6, "no way for a guard to the counter: %s" % way)
	var house := Rect2(-23.4, -19.9, 9.4, 6.9)
	for q: Array in [["round the west side", Vector3(-22.0, 0, -21.5), Vector3(-22.0, 0, -11.5)], ["through the gap at the station", Vector3(-14.5, 0, -21.0), Vector3(-14.5, 0, -11.5)]]:
		var p := nav.path(q[1], q[2])
		_check(p.size() > 1 and p[p.size() - 1].distance_to(q[2]) < 0.6, "no way " + str(q[0]))
		for i in range(1, p.size()):
			for k in 11:
				var at := p[i - 1].lerp(p[i], k / 10.0)
				_check(not house.has_point(Vector2(at.x, at.z)), "a guard walks into the wall at %s, %s" % [at, q[0]])
	for i in nav.nav_mesh.get_polygon_count():  # nobody is sent onto the roof
		for v in nav.nav_mesh.get_polygon(i):
			var c := nav.nav_mesh.get_vertices()[v]
			if house.has_point(Vector2(c.x, c.z)) and c.y > 0.6:
				_check(false, "walkable at %s" % c)
				return

# A raid that ends in the bar leaves the night as it was.
func _leave() -> void:
	var env := (_depot.get_node("WorldEnvironment") as WorldEnvironment).environment
	_player.global_position = Vector3(-17.0, 0.05, -16.6)
	_bar.call("_process", 0.0)
	_check(env.fog_depth_end < 20.0, "no fog of the room")
	_depot.free()
	_check(env.fog_depth_end > 40.0, "the room's fog stays in memory: %.1f" % env.fog_depth_end)
