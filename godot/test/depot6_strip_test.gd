# Headless test of depot 6 stage 6c part B2 (#507, scripts/depot6/depot6_strip.gd): canteen + baths and the material store.
#   godot --headless --path godot -s res://test/depot6_strip_test.gd
# Checks: the player WALKS in from outside through the canteen door to the serving hatch, through the kitchen door into the
# kitchen and through the bath door into the bath; through the store door to the foot of the stairs, up them onto the mezzanine
# (standing) and, from the store, through the door into the issue room; the hatch and issue window are real gaps (a ray at eye
# height passes, the wall beside blocks); no prop collider stands in a keep-out; at most 10 % of the props were dropped.
# Prints "DEPOT6 STRIP OK" (exit 0) or "DEPOT6 STRIP FAIL: <reason>" (exit 1).
extends SceneTree

const TIMEOUT_MS := 240000

var _fails: Array[String] = []
var _builder: Node3D
var _player: CharacterBody3D
var _space: PhysicsDirectSpaceState3D
var _started_ms := 0

func _initialize() -> void:
	Depot6Doors.start_open = true  # this test walks through the doorways; the doors themselves: doors_test.gd
	_started_ms = Time.get_ticks_msec()
	DirAccess.remove_absolute("user://save.json")
	_run()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _ticks(n: int) -> void:
	for i in n:
		await physics_frame

func _face(d: Vector2) -> void:
	_player.rotation.y = atan2(-d.x, -d.y)

# Puts the player at `from` facing `to`, holds W until it is past `to` (or time runs out). Returns where it ended.
func _walk(from: Vector3, to: Vector3, seconds: float) -> Vector3:
	_player.global_position = from
	_player.velocity = Vector3.ZERO
	_face(Vector2(to.x - from.x, to.z - from.z))
	await _ticks(3)
	Input.action_press("move_forward")
	var d := Vector2(to.x - from.x, to.z - from.z)
	for i in int(seconds * 60.0):
		await physics_frame
		var p := _player.global_position
		if Vector2(p.x - from.x, p.z - from.z).dot(d) >= d.length_squared():
			break
	Input.action_release("move_forward")
	await _ticks(10)
	return _player.global_position

# Walks from a to b (y 0 unless given) and checks it got there (97 % of the way) at floor height y.
func _reach(what: String, a: Vector3, b: Vector3, y := 0.0) -> void:
	var p: Vector3 = await _walk(a, b, 8.0)
	var d := Vector2(b.x - a.x, b.z - a.z)
	var prog := Vector2(p.x - a.x, p.z - a.z).dot(d) / d.length_squared()
	_check(prog >= 0.97 and absf(p.y - y) < 0.25, "%s: got %.0f%% of the way, ended (%.2f, %.2f, %.2f)" % [what, 100.0 * prog, p.x, p.y, p.z])

func _ray_open(from: Vector3, to: Vector3) -> bool:
	return _space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to)).is_empty()

func _run() -> void:
	var packed := load("res://scenes/places/depot6.tscn") as PackedScene
	_builder = packed.instantiate()
	root.add_child(_builder)
	await _ticks(3)
	_player = _builder.get_node("Player") as CharacterBody3D
	_space = root.get_world_3d().direct_space_state
	var st: Dictionary = _builder.strip
	_check(not st.is_empty(), "Depot6Strip.build gave nothing")
	_check(int(st.get("lamperia_quads", 0)) > 30, "too few lamperia / tile quads: %s" % st.get("lamperia_quads"))
	_check(int(st.get("floor_quads", 0)) == 2, "floor quads %s, wanted 2" % st.get("floor_quads"))
	_check((st.get("doors", []) as Array).size() >= 2, "the two outer doors were not found: %s" % (st.get("doors", []) as Array).size())
	_test_props(st)
	_test_gaps()
	_test_photo_wall()
	_test_canteen_shape()
	# canteen: in from the west door, to the hatch, into the kitchen, into the bath
	await _reach("canteen door to hatch", Vector3(16.5, 0.0, 68.5), Vector3(20.8, 0.0, 68.6))
	await _test_porch()
	await _reach("kitchen door", Vector3(23.7, 0.0, 68.6), Vector3(23.7, 0.0, 71.0))
	await _reach("bath door", Vector3(22.0, 0.0, 65.0), Vector3(22.0, 0.0, 62.4))
	# store: door, aisle, foot of the stairs, up the stairs, then the issue room
	await _reach("store door to the aisle", Vector3(16.5, 0.0, 86.5), Vector3(21.4, 0.0, 86.5))
	await _reach("aisle to the stairs foot", Vector3(21.4, 0.0, 86.5), Vector3(21.4, 0.0, 92.6))
	await _reach("stairs foot to the mezzanine", Vector3(19.4, 0.0, 93.0), Vector3(19.4, 3.0, 87.0), 3.0)
	_check(not bool(_player.get("_crouched")), "the player is crouched on the mezzanine")
	await _reach("mezzanine landing", Vector3(19.4, 3.0, 87.0), Vector3(22.4, 3.0, 86.5), 3.0)
	await _reach("issue room door", Vector3(23.9, 0.0, 92.5), Vector3(23.9, 0.0, 95.8))
	_finish()

# No prop collider (floor 0 or the mezzanine) stands in a keep-out of its floor; at most 10 % dropped.
func _test_props(st: Dictionary) -> void:
	var placed := int(st["props_placed"])
	var dropped: Array = st["props_dropped"]
	print("strip props: %d placed, %d dropped %s" % [placed, dropped.size(), dropped])
	_check(placed > 40, "too few props placed: %d" % placed)
	_check(float(dropped.size()) <= 0.1 * float(placed + dropped.size()), "more than 10 %% of the props dropped: %s" % [dropped])
	for e in st["colliders"]:
		var bb: AABB = e[1]
		var r := Rect2(bb.position.x, bb.position.z, bb.size.x, bb.size.z).grow(-0.002)
		for list in [st["keep_hard"], st["keep_soft"]]:
			for k in list:
				if int(k[0]) == int(e[0]) and (k[1] as Rect2).intersects(r):
					_fails.append("a collider at (%.2f, %.2f) floor %d stands in the keep-out %s" % [bb.position.x, bb.position.z, int(e[0]), k[1]])
	_check((st["colliders"] as Array).size() > 30, "too few prop colliders: %d" % (st["colliders"] as Array).size())

# The canteen's porch (#804): in from the road and out again, past both door posts; its walls and roof are solid, the door leaf
# still swings both ways, and a guard's path from the road to the dining room goes through it.
func _test_porch() -> void:
	await _reach("road to porch to canteen", Vector3(14.0, 0.0, 68.5), Vector3(20.5, 0.0, 68.5))
	await _reach("canteen to porch to road", Vector3(20.5, 0.0, 68.5), Vector3(14.0, 0.0, 68.5))
	await _reach("in along the south post", Vector3(14.5, 0.0, 68.3), Vector3(20.5, 0.0, 68.3))
	await _reach("out along the north post", Vector3(20.5, 0.0, 68.7), Vector3(14.5, 0.0, 68.7))
	_check(not _ray_open(Vector3(17.3, 1.3, 66.5), Vector3(17.3, 1.3, 68.5)), "the porch has no south wall")
	_check(not _ray_open(Vector3(17.3, 1.3, 70.5), Vector3(17.3, 1.3, 68.5)), "the porch has no north wall")
	_check(not _ray_open(Vector3(17.3, 2.0, 68.5), Vector3(17.3, 4.0, 68.5)), "the porch has no roof")
	var found := false
	for d in (_builder.find_child("Doors", true, false) as Depot6Doors).doors:
		if d.global_position.distance_to(Vector3(18.2, 0.0, 67.9)) < 1.5 and d.width > 1.1:
			found = true
			_check(d.free_sides[1] and d.free_sides[-1], "the canteen door hits the porch: free sides %s" % d.free_sides)
	_check(found, "no leaf in the canteen's outer door")
	var nav := _builder.find_children("*", "NavigationRegion3D", true, false)
	_check(not nav.is_empty(), "no walkable mesh")
	if not nav.is_empty():
		var map := (nav[0] as NavigationRegion3D).get_navigation_map()
		for i in 120:  # the mesh joins its map a few steps after the build
			if NavigationServer3D.map_get_iteration_id(map) > 0:
				break
			await physics_frame
		var goal := Vector3(22.0, 0.0, 68.5)
		var path := NavigationServer3D.map_get_path(map, Vector3(13.0, 0.0, 60.0), goal, true)
		var through := false
		for i in range(1, path.size()):
			var hit: Variant = Geometry2D.segment_intersects_segment(Vector2(path[i - 1].x, path[i - 1].z), Vector2(path[i].x, path[i].z), Vector2(16.5, 67.9), Vector2(16.5, 69.1))
			through = through or hit != null
		_check(path.size() > 1 and path[-1].distance_to(goal) < 0.6 and through, "a guard's path into the canteen does not use the porch: %s" % [path])

# The dining room's east wall is drawn with the photo paint of its own (strip.json "skin"), inside the canteen and nowhere else.
func _test_photo_wall() -> void:
	var mat: Material = Depot6Merge._materials.get("layer:canteen_wall")
	_check(mat is ShaderMaterial, "no photo material for the canteen walls")
	var room := AABB(Vector3(18.0, -0.1, 58.0), Vector3(7.0, 4.8, 15.0))
	var verts := 0
	for m: MeshInstance3D in _builder.find_children("*", "MeshInstance3D", true, false):
		if m.mesh == null:
			continue
		for s in m.mesh.get_surface_count():
			if mat == null or m.get_active_material(s) != mat:
				continue
			for v: Vector3 in m.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
				_check(room.has_point(m.global_transform * v), "canteen photo paint outside the canteen: %s" % [m.global_transform * v])
				verts += 1
	print("canteen photo paint: %d vertices" % verts)
	_check(verts >= 18, "the canteen's photo paint is not drawn: %d vertices" % verts)

# The canteen's outside is the baked shape (#804): it stands in the map, and nothing of it hangs in the doorway or the porch's
# way in, where only the colliders would tell a player that it is not there.
func _test_canteen_shape() -> void:
	var nodes := _builder.find_children("shapes_canteen*", "MeshInstance3D", true, false)
	_check(nodes.size() == 1, "canteen shape: %d meshes, wanted 1" % nodes.size())
	var way := AABB(Vector3(16.3, 0.03, 67.9), Vector3(1.9, 2.17, 1.2)).grow(-0.004)
	var inside := 0
	var tris := 0
	for n: MeshInstance3D in nodes:
		var faces := n.global_transform * n.mesh.get_faces()
		for i in range(0, faces.size(), 3):
			tris += 1
			if _cuts(faces.slice(i, i + 3), way):
				inside += 1
	print("canteen shape: %d triangles, %d in the doorway" % [tris, inside])
	_check(inside == 0, "%d triangles of the canteen's shape hang in its doorway" % inside)
	_check(tris > 1000 and tris <= 6000, "canteen shape has %d triangles, wanted up to 6000" % tris)

# Is any part of the triangle inside the box? Cuts it down by the box's six sides and looks whether something is left.
func _cuts(poly: PackedVector3Array, box: AABB) -> bool:
	for axis in 3:
		for sg: float in [1.0, -1.0]:
			var edge := box.position[axis] if sg > 0.0 else box.end[axis]
			var kept := PackedVector3Array()
			for i in poly.size():
				var a := poly[i]
				var b := poly[(i + 1) % poly.size()]
				var da := (a[axis] - edge) * sg
				var db := (b[axis] - edge) * sg
				if da >= 0.0:
					kept.append(a)
				if (da >= 0.0) != (db >= 0.0):
					kept.append(a.lerp(b, da / (da - db)))
			poly = kept
			if poly.is_empty():
				return false
	return true

# The hatch and the issue window are open at eye height (1.3 m) and the wall beside them is closed.
func _test_gaps() -> void:
	# the counter on the sill is a collider at 0.9..0.95: shoot above it (1.3) through the gap, and through the wall beside it
	_check(_ray_open(Vector3(20.8, 1.3, 68.0), Vector3(20.8, 1.3, 70.3)), "serving hatch is closed")
	_check(not _ray_open(Vector3(19.2, 1.3, 68.0), Vector3(19.2, 1.3, 70.3)), "the kitchen wall beside the hatch is open")
	_check(_ray_open(Vector3(21.8, 1.3, 93.0), Vector3(21.8, 1.3, 95.2)), "issue window is closed")
	_check(not _ray_open(Vector3(20.2, 1.3, 93.0), Vector3(20.2, 1.3, 95.2)), "the wall beside the issue window is open")

func _finish() -> void:
	var ms := Time.get_ticks_msec() - _started_ms
	if ms > TIMEOUT_MS:
		_fails.append("too slow: %d ms" % ms)
	if _fails.is_empty():
		print("DEPOT6 STRIP OK")
		quit(0)
	else:
		print("DEPOT6 STRIP FAIL: " + "; ".join(_fails))
		quit(1)
