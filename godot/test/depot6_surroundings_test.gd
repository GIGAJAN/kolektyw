# The wood beyond the fence of depot 6 (#746): it is there, it is only a picture (no colliders, no lights, no shadows), nobody can look
# through it, it stays cheap, and the player still cannot walk out into it.
#   godot --headless --path godot -s res://test/depot6_surroundings_test.gd
# Prints "DEPOT6_SURROUNDINGS OK" (exit 0) or "DEPOT6_SURROUNDINGS FAIL: <reason>" (exit 1).
extends SceneTree

const MAX_MESHES := 60  # agreed budget: at most 60 more draw calls and 15 000 more triangles
const MAX_TRIS := 15000
const CLOSED_H := 12.0  # higher than any eye on the map (tank walkway 10 m + 1.7 m)
const CLOSED_CARDS := 3  # so many cards one behind the other, everywhere

var _fails: Array[String] = []

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run()

func _run() -> void:
	root.get_node("Places").set("autostart", false)
	var map := (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(map)
	for i in 5:
		await physics_frame
	var node := map.get_node_or_null("Surroundings")
	_check(node != null, "no Surroundings node")
	if node != null:
		_check(node.find_children("*", "CollisionObject3D", true, false).is_empty() and node.find_children("*", "CollisionShape3D", true, false).is_empty(), "the surroundings must have no colliders")
		_check(node.find_children("*", "Light3D", true, false).is_empty(), "the surroundings must have no lights")
		_cost(node)
		_closed(node)
	_sheet()
	var player := map.get_node("Player") as CharacterBody3D
	for z: float in [-38.0, -34.5, -16.0, 0.0, 9.6, 26.0, 40.0, 62.0, 98.0, 150.0]:  # at the gaps as well as at the trees
		_check(player.test_move(Transform3D(Basis.IDENTITY, Vector3(99.0, 0.3, z)), Vector3(5, 0, 0)), "the player can walk out of the map at z %.1f" % z)
	if _fails.is_empty():
		print("DEPOT6_SURROUNDINGS OK")
	else:
		print("DEPOT6_SURROUNDINGS FAIL: " + "; ".join(_fails))
	quit(0 if _fails.is_empty() else 1)

func _cost(node: Node) -> void:
	var tris := 0
	for mi: MeshInstance3D in node.get_children():
		_check(mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "%s casts a shadow" % mi.name)
		if mi.mesh.surface_get_primitive_type(0) == Mesh.PRIMITIVE_TRIANGLES:
			tris += (mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	print("surroundings: %d meshes, %d triangles" % [node.get_child_count(), tris])
	_check(node.get_child_count() <= MAX_MESHES, "%d meshes" % node.get_child_count())
	_check(tris <= MAX_TRIS, "%d triangles" % tris)

# Looking east from any place along the map edge, a few tall cards must stand one behind the other (in a gap: at its far end).
func _closed(node: Node) -> void:
	var spans: Array[Vector2] = []
	for mi: MeshInstance3D in node.get_children():
		if not String(mi.name).begins_with("Wood_") or String(mi.name).begins_with("Wood_9999"):  # 9999 = chimney, pylons, horizon
			continue
		var v: PackedVector3Array = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for i in range(0, v.size(), 6):  # a card: foot, foot, top, foot, top, top
			if v[i + 2].y >= CLOSED_H:
				spans.append(Vector2(minf(v[i].z, v[i + 1].z), maxf(v[i].z, v[i + 1].z)))
	var least := 999
	var where := 0.0
	var z := -52.0
	while z <= 168.0:
		var n := 0
		for s in spans:
			if s.x <= z and s.y >= z:
				n += 1
		if n < least:
			least = n
			where = z
		z += 0.5
	print("thinnest place of the wood: %d tall cards at z %.1f" % [least, where])
	_check(least >= CLOSED_CARDS, "the wood is open at z %.1f" % where)

func _sheet() -> void:
	var img := (load(Depot6Surroundings.SHEET) as Texture2D).get_image()
	var allowed := {}
	for c in ((Palette.new().get_script() as GDScript).get_script_constant_map() as Dictionary).values():
		if c is Color:
			allowed[(c as Color).to_rgba32()] = true
	var seen := {}
	for y in 512:
		for x in 512:
			var c := img.get_pixel(x, y)
			if c.a > 0.5:
				seen[c.to_rgba32()] = true
	_check(img.get_size() == Vector2i(512, 512) and img.has_mipmaps(), "the sheet should be 512 x 512 with mipmaps")
	_check(seen.size() <= 24, "%d colours on the sheet" % seen.size())
	for c: int in seen:
		_check(allowed.has(c), "colour %08x is not in the palette" % c)
