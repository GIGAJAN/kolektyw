# The station bar «ПРОМИЛЬЧИК» standing in depot 6 (#1123, scripts/depot6/depot6_bar.gd), on the real depot scene: it stands where
# the data says, the real player walks from the road in through its door, round the counter, out and round to the platform side,
# walls and window stop him, the guards' mesh goes round and into it, its lamps count where they should, nothing grows in it.
#   godot --headless --path godot -s res://test/depot6_bar_test.gd        prints "DEPOT6 BAR OK"
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const FOOT := Rect2(-23.4, -19.9, 9.4, 6.9)    # outer faces of the walls, x and z
const ROOM := Rect2(-23.2, -19.7, 9.0, 6.5)    # inside them
const DOOR_X := Vector2(-17.1, -16.2)
const STEP := 3.0  # metres a second

var _bad := 0
var _place: Node3D
var _player: CharacterBody3D
var _bar: Depot6Bar
var _door: SwingDoor

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	load("res://scripts/depot6/depot6_guards.gd").set("roll_places", false)
	root.get_node("Places").set("autostart", false)
	_run()

func _check(ok: bool, what: String) -> void:
	if not ok:
		_bad += 1
		print("FAIL: ", what)

func _run() -> void:
	_place = (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(_place)
	_player = _place.get_node("Player") as CharacterBody3D
	await process_frame
	var nav: Depot6Nav = _place.get("nav")
	var t0 := Time.get_ticks_msec()
	while not nav.ready_ok and Time.get_ticks_msec() - t0 < 60000:
		await physics_frame
	for g in get_nodes_in_group("guard"):
		g.queue_free()  # nobody to catch the walker
	_bar = _place.get("bar")
	var doors: Depot6Doors = _place.get_node("Doors")
	_door = doors.doors.back()
	for i in 10:
		await physics_frame
	_parts()
	_trees()
	_nav(nav)
	await _walk()
	await _light()
	_build_time()
	print("DEPOT6 BAR OK" if _bad == 0 else "DEPOT6 BAR FAILED: %d" % _bad)
	quit(0 if _bad == 0 else 1)

func _parts() -> void:
	var items: Array = GameData.load_data("depot6/buildings")["ITEMS"].filter(func(i: Dictionary) -> bool: return i["id"] == "bar")
	var r: Dictionary = items[0]["rect"]
	_check(Rect2(r["x0"], r["z0"], r["x1"] - r["x0"], r["z1"] - r["z0"]).is_equal_approx(FOOT), "the item's footprint is %s" % [r])
	for p: String in ["Look/Chairs", "Look/Tables", "Look/Counter", "Look/NeonLit", "Outside/OutRoof", "Outside/OutCanopy", "Outside/OutBench", "Bulb", "Lamp", "Wash", "Neon/Light", "CanopyLamp", "RoomAir"]:
		_check(_bar.has_node(p), "missing " + p)
	for p: String in ["Look/Night", "Look/Door", "Outside/OutGroundA", "Outside/OutEdgeCut", "Outside/OutLeaf"]:
		_check(not _bar.has_node(p), "should not be here: " + p)
	# the walls stand on the footprint and nothing of the sample's little world came along
	var box := AABB()
	for cs: CollisionShape3D in _place.get_node("bar/Colliders").get_children():
		var size := (cs.shape as BoxShape3D).size
		var one := cs.global_transform * AABB(-size * 0.5, size)
		box = one if box.size == Vector3.ZERO else box.merge(one)
	_check(box.position.x > -23.8 and box.end.x < -13.6 and box.position.z > -21.1 and box.end.z < -12.2 and box.end.y < 4.6, "colliders reach %s" % box)
	var space := _place.get_world_3d().direct_space_state
	var tops := []
	for z: float in [-12.7, -15.0, -18.0, -20.1]:  # the roof climbs from the platform side to the road
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(-19.6, 9.0, z), Vector3(-19.6, 0.5, z)))
		tops.append(snappedf((hit["position"] as Vector3).y, 0.01) if not hit.is_empty() else 0.0)
	_check(tops[0] > 2.5 and tops[0] < tops[1] and tops[1] < tops[2] and tops[2] < tops[3], "roof heights from the back: %s" % [tops])
	print("roof height from back to road: %s" % [tops])
	# the door is the depot's last one, wears the bar's leaf and stands in the gap, shut
	_check(_door is SwingDoor and _door == _bar.door and _door.want == 0, "the last door is not the bar's shut one: %s want %d" % [_door.name, _door.want])
	var leaf := _door.get_node("Pivot/Leaf") as MeshInstance3D
	var lb := leaf.global_transform * leaf.get_aabb()
	_check(lb.position.x > DOOR_X.x - 0.05 and lb.end.x < DOOR_X.y + 0.05 and lb.position.z > -19.95 and lb.end.z < -19.55 and lb.end.y < 2.1, "the leaf is at %s" % lb)
	# drawn: the room's things stop sooner than what closes the house, which stays past the end of the fog
	var near := (_bar.get_node("Look/Chairs") as MeshInstance3D).visibility_range_end
	for p: String in ["Look/South", "Look/Window", "Outside/OutRoof", "Outside/OutBack"]:
		var far := (_bar.get_node(p) as MeshInstance3D).visibility_range_end
		_check(near > 0.0 and far > near and far >= 60.0, "%s is drawn to %.0f m, the chairs to %.0f m" % [p, far, near])
	# echo and floor
	var rooms: Array = GameData.load_data("acoustics")["GODOT"]["rooms"]["depot"].filter(func(b: Dictionary) -> bool: return b["id"] == "bar")
	_check(rooms.size() == 1 and rooms[0]["preset"] == "small", "echo room: %s" % [rooms])
	var floors := get_nodes_in_group("surface_map")[0] as Node
	for at: Vector3 in [Vector3(-18, 0, -16), Vector3(-16.65, 0.02, -19.5), Vector3(-22.6, 0, -13.6)]:
		_check(String(floors.call("surface_at", at)) == "concrete", "floor at %s is %s" % [at, floors.call("surface_at", at)])

func _trees() -> void:
	var keep := [FOOT.grow(0.2), Rect2(-17.6, -22.0, 1.9, 2.1)]  # the house and the way to its door
	var zone := _place.get_node("trees")
	var inside := 0
	for cs: Node3D in zone.get_node("Colliders").get_children():
		inside += int(keep.any(func(r: Rect2) -> bool: return r.has_point(Vector2(cs.global_position.x, cs.global_position.z))))
	for mi in zone.find_children("*", "MeshInstance3D", true, false):
		for v: Vector3 in (mi as MeshInstance3D).mesh.get_faces():
			var w := (mi as MeshInstance3D).global_transform * v
			inside += int(keep.any(func(r: Rect2) -> bool: return r.has_point(Vector2(w.x, w.z))))
	_check(inside == 0, "%d points of trees or bushes in the bar" % inside)

func _nav(nav: Depot6Nav) -> void:
	_check(nav.ready_ok, "the guards' mesh is not ready")
	var gate := Vector3(31.5, 0.0, 33.0)
	var road := Vector3(-16.65, 0.0, -21.6)
	var behind := Vector3(-18.0, 0.0, -11.0)
	var room := Vector3(-16.8, 0.0, -16.3)
	var around := nav.path(road, behind)
	for t: Array in [["the road by the door", gate, road], ["behind the bar", road, behind], ["into the bar", gate, room]]:
		var p := nav.path(t[1], t[2])
		var end := p[p.size() - 1] if not p.is_empty() else Vector3.INF
		_check(Vector2(end.x - t[2].x, end.z - t[2].z).length() < 0.5, "no way to %s: ends at %s" % [t[0], end])
	var through := 0
	for i in range(1, around.size()):
		for k in 41:
			var at := around[i - 1].lerp(around[i], k / 40.0)
			through += int(FOOT.grow(-0.05).has_point(Vector2(at.x, at.z)))
	_check(through == 0, "the way round the bar goes through it")
	var nm := nav.nav_mesh
	var verts := nm.get_vertices()
	var walls := 0
	var high := 0
	var within := 0
	for i in nm.get_polygon_count():
		var c := Vector3.ZERO
		for vi in nm.get_polygon(i):
			c += verts[vi] / float(nm.get_polygon(i).size())
		if not FOOT.has_point(Vector2(c.x, c.z)):
			continue
		within += 1
		high += int(c.y > 0.5)
		walls += int(not ROOM.has_point(Vector2(c.x, c.z)) and not (c.x > DOOR_X.x and c.x < DOOR_X.y and c.z < ROOM.position.y))
	_check(within > 5 and walls == 0 and high == 0, "mesh in the bar: %d polygons, %d in walls, %d up high" % [within, walls, high])

# --- walking ----------------------------------------------------------------------------------------------------------

# With the real player body, straight from point to point; false = something stopped him.
func _go(way: Array) -> bool:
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
		if left <= 0.0:
			print("stopped at %s on the way to %s" % [_player.global_position, to])
			return false
		if absf(_player.global_position.y) > 0.08:
			print("at height %.2f near %s" % [_player.global_position.y, to])
			return false
	return true

func _put(at: Vector3) -> void:
	_player.global_position = at
	_player.velocity = Vector3.ZERO
	_place.call("update_cells")

func _blocked(from: Vector2, step: Vector2) -> bool:
	return _player.test_move(Transform3D(Basis.IDENTITY, Vector3(from.x, 0.05, from.y)), Vector3(step.x, 0, step.y))

func _walk() -> void:
	_player.set_physics_process(false)
	_put(Vector3(-16.65, 0.02, -24.5))  # on the station road
	for i in 20:
		await physics_frame
	for t: Array in [["the shop window", -18.6, -21.0, 0, 1], ["the front wall", -22.9, -21.0, 0, 1], ["the wall right of the door", -15.0, -21.0, 0, 1], ["the shut door", -16.65, -20.6, 0, 1],
			["the back wall", -19.6, -12.1, 0, -1], ["the west wall", -24.4, -16.0, 1, 0], ["the east wall", -13.0, -16.0, -1, 0],
			["the window from inside", -20.0, -19.0, 0, -1], ["the back wall from inside", -17.0, -14.0, 0, 1], ["the west wall from inside", -22.5, -17.0, -1, 0], ["the east wall from inside", -15.0, -17.0, 1, 0]]:
		_check(_blocked(Vector2(t[1], t[2]), Vector2(t[3], t[4]) * 1.4), "walked through " + str(t[0]))
	_check(await _go([Vector2(-16.65, -20.6)]), "no way from the road to the door")
	_door.asked.emit(_door)  # what E does
	for i in 90:
		await physics_frame
	_check(_door.want != 0 and _door.is_still(), "the door did not open: %d" % _door.want)
	_check((_door.get_node("Pivot") as Node3D).global_basis.x.z > 0.95, "the leaf swings out to the road")
	var way := [Vector2(-16.7, -19.1), Vector2(-16.8, -16.3), Vector2(-19.65, -16.3), Vector2(-21.2, -16.1), Vector2(-21.2, -15.15)]
	_check(await _go(way), "no way in to the counter")
	var behind := [Vector2(-22.75, -15.3), Vector2(-22.75, -13.65), Vector2(-20.8, -13.65)]
	_check(await _go(behind), "no way behind the counter")
	behind.reverse()
	behind.append(Vector2(-21.2, -15.15))
	way.reverse()
	way.append(Vector2(-16.65, -21.0))
	_check(await _go(behind + way), "no way out again")
	_door.asked.emit(_door)
	for i in 90:
		await physics_frame
	_check(_door.want == 0 and _blocked(Vector2(-16.65, -20.6), Vector2(0, 1.4)), "the door does not shut")
	_check(await _go([Vector2(-13.1, -21.0), Vector2(-13.1, -11.0), Vector2(-18.0, -10.8)]), "no way between the bar and the station")

# --- light ------------------------------------------------------------------------------------------------------------

# What the guards' eyes would get from the lamps and the sky, my own torch off.
func _light_at(at: Vector3) -> float:
	_put(at)
	for i in 40:
		await physics_frame
		await process_frame
	return float(_player.get("stealth").get("ambient"))

func _light() -> void:
	(_player.get_node("Head/Camera3D/Flashlight") as SpotLight3D).visible = false
	var yard := await _light_at(Vector3(-20.0, 0.02, -11.4))
	_check(not _bar.inside and (_lamp("Bulb").light_cull_mask & 1) == 0 and (_lamp("Lamp").light_cull_mask & 1) == 0, "the room's lamps reach the yard")
	var door := await _light_at(Vector3(-16.65, 0.02, -20.35))
	_check(door > yard + 0.1, "the canopy lamp: at the door %.3f, behind the bar %.3f" % [door, yard])
	var room := await _light_at(Vector3(-20.6, 0.02, -15.6))
	_check(_bar.inside and (_lamp("Bulb").light_cull_mask & 1) == 1 and (_lamp("Wash").light_cull_mask & 1) == 0 and (_lamp("Neon/Light").light_cull_mask & 1) == 0, "lamps while I am inside")
	_check(room > yard and String(_player.get("stealth").get("surface")) == "concrete", "in the room: light %.3f, floor %s" % [room, _player.get("stealth").get("surface")])
	print("stealth light: at the door %.3f, dark back yard %.3f (in the room by the counter %.3f)" % [door, yard, room])

func _lamp(path: String) -> Light3D:
	return _bar.get_node(path) as Light3D

# The bar's own share of the depot's build (its two baked scenes are loaded here already, as after the first raid).
func _build_time() -> void:
	var zone := Depot6Zone.new("bar", _place.get("cfg"), 10.0)
	var holder := Node3D.new()
	var best := INF
	for i in 3:
		var t0 := Time.get_ticks_usec()
		var one := Depot6Bar.build(holder, zone)
		best = minf(best, (Time.get_ticks_usec() - t0) / 1000.0)
		one.free()
	holder.free()
	print("bar build: %.1f ms" % best)
