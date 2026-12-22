# Hall walls from our own photos (#660): the listed gables carry the photo brick outside and the old brick inside, every wall gets
# its own size but the same recipe, the pictures keep to the palette, and the wagon hall's west lamp has its hard shadow.
#   godot --headless --path godot -s res://test/depot6_wall_photo_test.gd      prints "DEPOT6_WALL_PHOTO OK"
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const OWN := ["along_z", "wall", "seed", "holes", "hole_count"]  # the only things a wall may set for itself

var _fails := 0

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run()

func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL: " + what)

func _run() -> void:
	_pictures()
	var map := (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(map)
	await physics_frame
	await physics_frame
	var area := {}  # material -> m2 of its outward (west) faces
	for n in map.find_children("*", "MeshInstance3D", true, false):
		var m := n as MeshInstance3D
		for s in (m.mesh.get_surface_count() if m.mesh != null else 0):
			var mat := m.get_active_material(s) as ShaderMaterial
			if mat == null or mat.shader != WallPhoto.SHADER:
				continue
			var a := m.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var nn: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
			for i in range(0, v.size(), 3):
				if nn[i].x < -0.5:
					area[mat] = float(area.get(mat, 0.0)) + (v[i + 1] - v[i]).cross(v[i + 2] - v[i]).length() * 0.5
	var walls: Array = GameData.load_data("wall_photo")["walls"]
	_check(area.size() == walls.size(), "%d walls carry the photo brick (want %d)" % [area.size(), walls.size()])
	var first: ShaderMaterial = null
	for mat: ShaderMaterial in area:
		var w: Vector4 = mat.get_shader_parameter("wall")
		print("wall %.1f..%.1f, %.1f m high, %d openings: %.0f m2 of photo brick" % [w.x, w.y, w.w, mat.get_shader_parameter("hole_count"), area[mat]])
		_check(area[mat] > (w.y - w.x) * (w.w - w.z) * 0.7, "a photo wall is mostly not covered")
		_check(not (mat.get_shader_parameter("bricks") as Array).has(null) and mat.get_shader_parameter("masks") != null, "a photo wall lacks a picture")
		if first == null:
			first = mat
		for u in WallPhoto.SHADER.get_shader_uniform_list():
			var id := String(u["name"])
			if not id in OWN:
				_check(mat.get_shader_parameter(id) == first.get_shader_parameter(id), "walls differ in '%s': the recipe must be the same for all" % id)
	var lamps := map.find_children("*", "SpotLight3D", true, false).filter(func(l): return l.has_meta("cobra") and l.shadow_enabled)
	_check(lamps.size() == 1, "%d wall lamps with shadows (want 1)" % lamps.size())
	for l: SpotLight3D in lamps:
		_check(absf(l.global_position.z - 42.0) < 0.1 and l.global_position.x < -88.0, "the shadowed lamp is not on the wagon hall's west gable")
		_check(is_equal_approx(l.light_energy, 5.0) and is_equal_approx(l.spot_range, 10.5) and l.shadow_blur == 0.0, "the lamp lost its own numbers (lamps.json light)")
		_check((-l.global_basis.z).x > 0.4, "the lamp is not tilted towards its wall")
	map.queue_free()
	await process_frame
	print("DEPOT6_WALL_PHOTO OK" if _fails == 0 else "DEPOT6_WALL_PHOTO FAIL: %d" % _fails)
	quit(0 if _fails == 0 else 1)

func _pictures() -> void:
	var pal := {}
	for v in (Palette.new().get_script() as GDScript).get_script_constant_map().values():
		if v is Color:
			pal[(v as Color).to_rgba32()] = true
	for n: String in WallPhoto.STATES:
		var img := Image.new()
		img.load_png_from_buffer(FileAccess.get_file_as_bytes(WallPhoto.TEX + "wall_brick_%s.png" % n))
		img.convert(Image.FORMAT_RGBA8)
		var data := img.get_data().to_int32_array()
		var seen := {}
		for d in data:
			seen[d] = true
		var bad := 0
		for d: int in seen:
			var c := Color8(d & 255, (d >> 8) & 255, (d >> 16) & 255)
			bad += 0 if pal.has(c.to_rgba32()) else 1
		_check(bad == 0 and seen.size() <= 24 and maxi(img.get_width(), img.get_height()) <= 512, "wall_brick_%s: %d colours, %d outside the palette" % [n, seen.size(), bad])
