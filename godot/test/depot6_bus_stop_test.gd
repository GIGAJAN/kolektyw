# The old concrete bus stop by the station road (#1152, scripts/depot6/depot6_bus_stop.gd, data/depot6/bus_stop.json), on the real
# depot scene: the real player walks from the road onto the slab and under the roof, walls stop him and hide him from behind,
# nothing grows through it, it has no light, and the guards can still walk along the road past it.
#   godot --headless --path godot --fixed-fps 60 -s res://test/depot6_bus_stop_test.gd        prints "DEPOT6 BUS STOP OK"
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const SLAB_TOP := 0.10

var _bad := 0
var _place: Node3D
var _player: CharacterBody3D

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
	for i in 10:
		await physics_frame
	_parts()
	_growth()
	_sight()
	_nav(nav)
	await _walk()
	print("DEPOT6 BUS STOP OK" if _bad == 0 else "DEPOT6 BUS STOP FAILED: %d" % _bad)
	quit(0 if _bad == 0 else 1)

# What is drawn lies on the boxes that stop you, turned the right way round, and stays cheap and dark.
func _parts() -> void:
	var zone := _place.get_node("busStop")
	var box := AABB()
	for cs: CollisionShape3D in zone.get_node("Colliders").get_children():
		var size := (cs.shape as BoxShape3D).size
		var one := cs.global_transform * AABB(-size * 0.5, size)
		box = one if box.size == Vector3.ZERO else box.merge(one)
	var drawn := AABB()
	var tris := 0
	var meshes := zone.find_children("*", "MeshInstance3D", true, false)
	for mi: MeshInstance3D in meshes:
		var one := mi.global_transform * mi.get_aabb()
		drawn = one if tris == 0 else drawn.merge(one)
		tris += mi.mesh.get_faces().size() / 3
	print("bus stop: %d triangles in %d mesh(es), drawn %s, solid %s" % [tris, meshes.size(), drawn, box])
	_check(box.grow(0.2).encloses(drawn), "the look sticks out of its boxes")
	_check(drawn.grow(0.1).encloses(box), "the look does not fill its boxes")
	_check(tris > 300 and tris < 2500, "%d triangles" % tris)
	_check(zone.find_children("*", "Light3D", true, false).is_empty(), "the stop has a lamp")
	_check(not Depot6BusStop.rect().intersects(Rect2(-20, -27, 40, 5)), "the slab lies on the station road")
	# a wall is drawn where a wall stops you: rays against the triangles, from inside to the back and out to the road
	var faces := PackedVector3Array()
	for mi: MeshInstance3D in meshes:
		for v in mi.mesh.get_faces():
			faces.append(mi.global_transform * v)
	_check(absf(_drawn_at(faces, Vector3(12.0, 1.5, -20.9), Vector3(0, 0, 1)) - 1.15) < 0.04, "the back wall is not drawn on its box")
	_check(_drawn_at(faces, Vector3(12.0, 1.5, -20.9), Vector3(0, 0, -1)) == INF, "the road side is drawn shut")

func _drawn_at(faces: PackedVector3Array, from: Vector3, dir: Vector3) -> float:
	var best := INF
	for i in range(0, faces.size(), 3):
		var hit: Variant = Geometry3D.ray_intersects_triangle(from, dir, faces[i], faces[i + 1], faces[i + 2])
		if hit != null:
			best = minf(best, from.distance_to(hit))
	return best

func _growth() -> void:
	var keep := Depot6BusStop.rect()
	var inside := 0
	for cs: Node3D in _place.get_node("trees/Colliders").get_children():
		inside += int(keep.has_point(Vector2(cs.global_position.x, cs.global_position.z)))
	for zone: String in ["trees", "old"]:
		for mi: MeshInstance3D in _place.get_node(zone).find_children("*", "MeshInstance3D", true, false):
			if mi.mesh == null:
				continue
			for v: Vector3 in mi.mesh.get_faces():
				var w := mi.global_transform * v
				inside += int(keep.has_point(Vector2(w.x, w.z)) and w.y < 3.0)
	_check(inside == 0, "%d points of trees or bushes in the bus stop" % inside)
	for r: Rect2 in _place.get("info")["bushes"]:
		_check(not keep.intersects(r), "a bush at %s in the bus stop" % r)

func _sight() -> void:
	var space := _place.get_world_3d().direct_space_state
	var me := Vector3(12.0, 1.5, -20.8)
	var skip: Array[RID] = [_player.get_rid()]
	var behind := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(12.0, 1.5, -17.0), me, 0xFFFFFFFF, skip))
	_check(not behind.is_empty() and absf((behind["position"] as Vector3).z + 19.6) < 0.05, "seen from behind through the wall: %s" % behind)
	_check(space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(12.0, 1.5, -24.5), me, 0xFFFFFFFF, skip)).is_empty(), "something stands between the road and the shelter")
	# feet and stones hear concrete, never the steel of the footbridge
	var floor_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(me, me + Vector3.DOWN * 3.0, 0xFFFFFFFF, skip))
	_check(absf((floor_hit["position"] as Vector3).y - SLAB_TOP) < 0.005, "the slab is at %s" % floor_hit["position"])
	var surface: String = load("res://scripts/throwing.gd").call("surface_of_hit", floor_hit, _place)
	_check(surface == "concrete", "the slab sounds like %s" % surface)

func _nav(nav: Depot6Nav) -> void:
	_check(nav.ready_ok, "the guards' mesh is not ready")
	var to := Vector3(20.0, 0.0, -24.5)
	var way := nav.path(Vector3(-20.0, 0.0, -24.5), to)
	_check(way.size() > 1, "no path along the road")
	if way.size() < 2:
		return
	var length := 0.0
	for i in range(1, way.size()):
		length += way[i].distance_to(way[i - 1])
	var end := way[way.size() - 1]
	_check(Vector2(end.x - to.x, end.z - to.z).length() < 0.5 and length < 42.0, "the road path ends at %s after %.1f m" % [end, length])
	print("guards' path along the road: %.1f m" % length)

# The keys the person presses, so his own step up onto the slab counts too.
func _go(to: Vector2, frames := 400) -> Vector3:
	for i in frames:
		var d := to - Vector2(_player.global_position.x, _player.global_position.z)
		if d.length() < 0.12:
			break
		_player.rotation.y = atan2(-d.x, -d.y)
		Input.action_press("move_forward")
		await physics_frame
	Input.action_release("move_forward")
	for i in 15:
		await physics_frame
	return _player.global_position

func _walk() -> void:
	_player.global_position = Vector3(12.0, 0.02, -24.5)  # on the station road
	_player.velocity = Vector3.ZERO
	for i in 30:
		await physics_frame
	var p := await _go(Vector2(12.0, -20.9))
	_check(Vector2(p.x - 12.0, p.z + 20.9).length() < 0.3 and absf(p.y - SLAB_TOP) < 0.03, "from the road he got to %s" % p)
	_check(String(_player.get("stealth").get("surface")) == "concrete", "his steps sound like %s" % _player.get("stealth").get("surface"))
	p = await _go(Vector2(12.0, -21.0))
	p = await _go(Vector2(10.6, -20.8))
	p = await _go(Vector2(8.0, -20.8), 150)
	_check(p.x > 10.15, "through the west wall to %s" % p)
	p = await _go(Vector2(16.0, -20.8), 300)
	_check(p.x < 14.05, "through the east wall to %s" % p)
	p = await _go(Vector2(13.75, -20.8))
	p = await _go(Vector2(13.75, -17.0), 200)  # past the end of the bench, straight at the back wall
	_check(p.z < -19.75 and p.z > -20.5, "at the back wall from inside he got to %s" % p)
	p = await _go(Vector2(13.75, -21.0))
	p = await _go(Vector2(12.0, -24.5))
	_check(p.z < -24.0, "no way out again: %s" % p)
	_player.global_position = Vector3(12.0, 0.05, -17.5)
	p = await _go(Vector2(12.0, -22.0), 200)
	_check(p.z > -19.6, "through the back wall from behind to %s" % p)
