# Headless test of depot 6's real-shaped props (#801, scripts/depot6/depot6_shapes.gd), first set: the garage cars.
#   godot --headless --path godot -s res://test/depot6_shapes_test.gd
# Checks: the set loads; exactly 4 cars stand, all 3 variants among them; each lies inside its collider box (grown by 6 cm);
# at most 1700 triangles each; every surface has a picture with a nearest + mipmap filter; every triangle's winding agrees
# with its normal. Prints "DEPOT6SHAPES OK" (exit 0) or "DEPOT6SHAPES FAIL: <reason>" (exit 1).
extends SceneTree

const PIECES := ["car_a", "car_b", "car_c"]
const MAX_TRIS := 1700
const SLACK := 0.06

var _fails: Array[String] = []

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _run() -> void:
	var zone := Depot6Zone.new("probe", {}, 0.0)
	for p in PIECES:
		Depot6Shapes.place(zone, "cars", p, {"o": Vector2.ZERO, "uv": Vector2(1, 0), "vv": Vector2(0, 1), "fy": 0.0})
	_check(zone.custom_meshes.size() >= 3, "the car set did not load")
	var builder: Node3D = (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(builder)
	await physics_frame
	await physics_frame
	var boxes: Array = []  # the colliders of the car bays: 1.6 x 1.4 x 3.4, either way round
	for c in builder.garages["colliders"]:
		var s: Vector3 = (c as AABB).size
		if absf(s.y - 1.4) < 0.01 and absf(minf(s.x, s.z) - 1.6) < 0.01 and absf(maxf(s.x, s.z) - 3.4) < 0.01:
			boxes.append(c)
	var cars: Array = []
	var seen := {}
	for mi in builder.find_children("car_*", "MeshInstance3D", true, false):
		cars.append(mi)
		seen[String(mi.name).substr(0, 5)] = true
	_check(cars.size() == 4 and boxes.size() == 4, "expected 4 cars and 4 car boxes, got %d and %d" % [cars.size(), boxes.size()])
	_check(seen.size() == PIECES.size(), "not every car variant is used: %s" % str(seen.keys()))
	var taken := {}
	for m in cars:
		var mi := m as MeshInstance3D
		var bb := mi.global_transform * mi.get_aabb()
		var inside := -1
		for i in boxes.size():
			if (boxes[i] as AABB).grow(SLACK).encloses(bb):
				inside = i
		_check(inside >= 0 and not taken.has(inside), "%s is not inside its own collider box: %s" % [mi.name, str(bb)])
		taken[inside] = true
		_surfaces(mi)
	if _fails.is_empty():
		print("DEPOT6SHAPES OK")
		quit(0)
	else:
		print("DEPOT6SHAPES FAIL: " + "; ".join(_fails))
		quit(1)

func _surfaces(mi: MeshInstance3D) -> void:
	var tris := 0
	for s in mi.mesh.get_surface_count():
		var mat := mi.mesh.surface_get_material(s) as BaseMaterial3D
		_check(mat != null and mat.albedo_texture != null and mat.texture_filter == BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS,
			"%s: no picture with a nearest + mipmap filter" % mi.name)
		var a := mi.mesh.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var wrong := 0
		for i in range(0, ix.size(), 3):
			var g := (v[ix[i + 1]] - v[ix[i]]).cross(v[ix[i + 2]] - v[ix[i]])
			if g.dot(n[ix[i]] + n[ix[i + 1]] + n[ix[i + 2]]) > 1e-7:  # Godot: clockwise is the front, so g points away from the normal
				wrong += 1
		_check(wrong == 0, "%s: %d triangles wound against their normal" % [mi.name, wrong])
		tris += ix.size() / 3
	print("DEPOT6SHAPES %s: %d triangles" % [mi.name, tris])
	_check(tris <= MAX_TRIS, "%s: %d triangles" % [mi.name, tris])
