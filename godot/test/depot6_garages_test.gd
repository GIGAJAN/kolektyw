# Headless test of depot 6 stage 6c part B1 (#507, scripts/depot6/depot6_garages.gd): garage leaves and interiors.
#   godot --headless --path godot -s res://test/depot6_garages_test.gd
# Checks: the player WALKS into one ajar garage of each row (g1, g2, g2b) from the alley, into garMur's ajar garage from the
# road, into the company garage through its vehicle gate and into its office through the person door; a closed garage of
# each row (and a closed brick garage) stops him; no prop collider stands in the door gap or 1 m inside it; about 40 % of
# the row garages are ajar; the garaz keep-outs (gate, person door) hold no prop.
# Also: no two faces of the garage sheets lie in one plane, and no hall floor ends level with an outer wall (both flickered).
# Prints "DEPOT6 GARAGES OK" (exit 0) or "DEPOT6 GARAGES FAIL: <reason>" (exit 1).
extends SceneTree

const TIMEOUT_MS := 240000

var _fails: Array[String] = []
var _builder: Node3D
var _player: CharacterBody3D
var _started_ms := 0

func _initialize() -> void:
	load("res://scripts/depot6/depot6_guards.gd").set("roll_places", false)  # walks laid out with the guards on their own beats (#1117)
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

# Fraction (0..1+) of the way from a to b (plan) that the player got.
func _progress(a: Vector3, b: Vector3, p: Vector3) -> float:
	var d := Vector2(b.x - a.x, b.z - a.z)
	return Vector2(p.x - a.x, p.z - a.z).dot(d) / d.length_squared()

func _walks_in(label: String, a: Vector3, b: Vector3) -> void:
	var end: Vector3 = await _walk(a, b, 8.0)
	_check(_progress(a, b, end) >= 0.97, "%s: walk stopped at %.0f%% (%.2f, %.2f)" % [label, 100.0 * _progress(a, b, end), end.x, end.z])

func _run() -> void:
	var packed := load("res://scenes/places/depot6.tscn") as PackedScene
	_builder = packed.instantiate()
	root.add_child(_builder)
	await _ticks(3)
	_player = _builder.get_node("Player") as CharacterBody3D
	var g: Dictionary = _builder.garages
	var list: Array = g["garages"]
	_check(list.size() == 22, "expected 22 garages (19 row + 3 brick), got %d" % list.size())
	_test_keepouts(g)
	_test_flicker()
	var ajar_rows := 0
	var rows := 0
	for gr in list:
		if gr["kind"] != "brick":
			rows += 1
			ajar_rows += 1 if gr["ajar"] else 0
	_check(ajar_rows >= 5 and ajar_rows <= 10, "ajar row garages: %d of %d" % [ajar_rows, rows])
	for pre in ["g1_", "g2_", "g2b_"]:  # one ajar and one closed garage of each row
		var done_open := false
		var done_closed := false
		for gr in list:
			if not String(gr["id"]).begins_with(pre) or gr["kind"] == "brick" or (pre == "g2_" and String(gr["id"]).begins_with("g2b_")):
				continue
			if gr["ajar"] and not done_open:
				done_open = true
				await _walks_in("ajar " + gr["id"], _v3(gr["from"]), _v3(gr["to"]))
			elif not gr["ajar"] and not done_closed:
				done_closed = true
				var a := _v3(gr["from"])
				var b := _v3(gr["to"])
				var end: Vector3 = await _walk(a, b, 4.0)
				_check(_progress(a, b, end) < 0.6, "closed %s did not stop the player (%.0f%%)" % [gr["id"], 100.0 * _progress(a, b, end)])
		_check(done_open and done_closed, "row %s lacks an ajar or a closed garage" % pre)
	for gr in list:
		if gr["kind"] == "brick":
			var a := _v3(gr["from"])
			var b := _v3(gr["to"])
			if gr["ajar"]:
				await _walks_in("brick " + gr["id"], a, b)
			else:
				var end: Vector3 = await _walk(a, b, 4.0)
				_check(_progress(a, b, end) < 0.6, "closed %s did not stop the player" % gr["id"])
	await _walks_in("garaz gate", Vector3(-11, 0.1, 124.0), Vector3(-11, 0.1, 118.5))
	await _walks_in("garaz person door", Vector3(-18, 0.1, 127.0), Vector3(-18, 0.1, 123.5))
	_finish()

func _v3(v: Vector2) -> Vector3:
	return Vector3(v.x, 0.1, v.y)

# Upright faces of a mesh with this shader, as [facing key, Rect2 on the wall (along, height)].
func _faces(shader: String, under: Node) -> Array:
	var out := []
	for m: MeshInstance3D in under.find_children("*", "MeshInstance3D", true, false):
		if m.mesh == null or String(m.name).begins_with("Moonlit"):
			continue
		for s in m.mesh.get_surface_count():
			var mat := m.get_active_material(s) as ShaderMaterial
			if mat == null or mat.shader == null or not mat.shader.resource_path.ends_with(shader):
				continue
			var arr := m.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var ix := PackedInt32Array(arr[Mesh.ARRAY_INDEX]) if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
			for i in range(0, ix.size(), 3):
				var a := m.global_transform * v[ix[i]]
				var b := m.global_transform * v[ix[i + 1]]
				var c := m.global_transform * v[ix[i + 2]]
				var n := (c - a).cross(b - a)
				if n.length() < 1e-4:
					continue
				n = n.normalized()
				for ax in [0, 2]:
					if absf(n[ax]) > 0.999:
						var box := AABB(a, Vector3.ZERO).expand(b).expand(c)
						var al: int = 2 - ax
						out.append(["%d|%d|%d" % [ax, signf(n[ax]), roundi(a[ax] * 500.0)], Rect2(box.position[al], box.position.y, box.size[al], box.size.y)])
	return out

func _test_flicker() -> void:
	var by := {}
	var sheets := _faces("shed_photo.gdshader", _builder)
	_check(sheets.size() > 500, "found only %d faces of garage sheet" % sheets.size())
	var bad := 0
	for f in sheets:
		for o: Rect2 in by.get(f[0], []):
			var q := o.intersection(f[1])
			# the two triangles of one quad share their box; anything else that overlaps is a second face in the plane
			if q.get_area() > 0.002 and not o.is_equal_approx(f[1]):
				bad += 1
		by.get_or_add(f[0], []).append(f[1])
	_check(bad == 0, "%d pairs of garage sheets lie in one plane and flicker" % bad)
	# the foot of the foundry: the plane of each outer wall, below the top of the floor
	var level := 0
	for f in _faces("hall_floor_photo.gdshader", _builder):
		var at: float = f[1].get_center().x
		if (f[0] in ["0|-1|-23000", "0|1|-11000"] and at > 109.0 and at < 140.0) or (f[0] in ["2|1|70000", "2|-1|54500"] and at > -46.0 and at < -22.0):
			level += 1
	_check(level == 0, "%d faces of the hall floors end in the outer face of the foundry" % level)

# No prop collider in a door gap or the 1 m inside it (and none in the garaz gate and person door keep-outs).
func _test_keepouts(g: Dictionary) -> void:
	for k in g["keep"]:
		var kr: Rect2 = k
		for c in g["colliders"]:
			var cb: AABB = c
			_check(not kr.intersects(Rect2(cb.position.x, cb.position.z, cb.size.x, cb.size.z)), "prop collider at (%.1f, %.1f) stands in a keep-out" % [cb.position.x, cb.position.z])
	var dropped: Array = g["dropped"]
	_check(dropped.size() <= 3, "too many garaz props dropped: %s" % str(dropped))
	_check(g["props"] >= 20, "too few interior pieces: %d" % g["props"])

func _finish() -> void:
	var ms := Time.get_ticks_msec() - _started_ms
	if ms > TIMEOUT_MS:
		_fails.append("too slow: %d ms" % ms)
	if _fails.is_empty():
		print("DEPOT6 GARAGES OK")
		quit(0)
	else:
		print("DEPOT6 GARAGES FAIL: " + "; ".join(_fails))
		quit(1)
