# Photo surfaces inside the wagon hall of depot 6 (#698): every surface is there and big enough, nothing of the old materials is left in
# its place, no triangle got lost, and the pictures keep to the palette.
#   godot --headless --path godot -s res://test/depot6_hall_skin_test.gd      prints "DEPOT6_HALL_SKIN OK"
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const MIN_M2 := {"floor": 850.0, "wall": 700.0, "column": 80.0, "pit": 250.0, "roof": 2500.0}  # measured: a little above these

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
	_moves_all()
	var map := (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(map)
	await physics_frame
	await physics_frame
	var area := {}
	var meshes := {}
	var old_floor := 0.0
	for m: MeshInstance3D in map.find_children("*", "MeshInstance3D", true, false):
		if m.mesh == null or m.mesh.get_surface_count() == 0:
			continue
		var mat := m.get_active_material(0)
		var path := mat.resource_path if mat != null else ""
		var what := path.get_file().get_basename().trim_prefix("hall_") if path.contains("layers/hall_") else ""
		if what == "" and not path.contains("js/js_floor"):
			continue
		var a := m.mesh.surface_get_arrays(0)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		for i in range(0, v.size(), 3):
			var m2 := (v[i + 1] - v[i]).cross(v[i + 2] - v[i]).length() * 0.5
			var c := m.global_position + (v[i] + v[i + 1] + v[i + 2]) / 3.0
			if what != "":
				area[what] = float(area.get(what, 0.0)) + m2
			elif c.x > -88.0 and c.x < -34.0 and c.z > 31.51 and c.z < 52.29:  # the neighbours' floor edges stand on the border
				old_floor += m2
		if what != "":
			meshes[what] = int(meshes.get(what, 0)) + 1
			for u in (mat as ShaderMaterial).shader.get_shader_uniform_list():
				var t: Variant = (mat as ShaderMaterial).get_shader_parameter(u["name"])
				if t is Array:
					_check(not (t as Array).has(null), "%s lacks a picture in %s" % [what, u["name"]])
	for what: String in MIN_M2:
		print("%s: %.0f m2 in %d mesh" % [what, area.get(what, 0.0), meshes.get(what, 0)])
		_check(float(area.get(what, 0.0)) > float(MIN_M2[what]) and meshes.get(what, 0) == 1, "surface '%s' is missing or cut up" % what)
	_check(old_floor < 0.01, "%.1f m2 of the old floor left in the wagon hall" % old_floor)
	map.queue_free()
	await process_frame
	print("DEPOT6_HALL_SKIN OK" if _fails == 0 else "DEPOT6_HALL_SKIN FAIL: %d" % _fails)
	quit(0 if _fails == 0 else 1)

# Moving triangles to another material must not lose or bend any.
func _moves_all() -> void:
	var zone := Depot6Zone.new("t", GameData.load_data("depot6/shells"), 40.0)
	zone.merge.box(-90.0, -80.0, 0.0, 0.1, 40.0, 60.0, "js:js_floor")
	zone.merge.box(-70.0, -60.0, 0.0, 0.1, 35.0, 45.0, "js:js_floor")
	var before := _tris(zone)
	var moved := Depot6HallSkin._move(zone, GameData.load_data("hall_photo"), "floor", func(c: Vector3, _n: Vector3) -> bool: return c.x > -75.0)
	_check(moved == 10 and _tris(zone) == before, "moved %d triangles (want 10), %d before, %d after" % [moved, before, _tris(zone)])

func _tris(zone: Depot6Zone) -> int:
	var n := 0
	for b: Dictionary in zone.merge._b.values():
		n += (b["v"] as PackedVector3Array).size() / 3
	return n

func _pictures() -> void:
	var pal := {}
	for v in (Palette.new().get_script() as GDScript).get_script_constant_map().values():
		if v is Color:
			pal[(v as Color).to_rgba32()] = true
	var names := {}
	for what: String in Depot6HallSkin.PICTURES:
		for list: Array in Depot6HallSkin.PICTURES[what].values():
			for n: String in list:
				names[n] = true
	for n: String in names:
		var img := Image.new()
		img.load_png_from_buffer(FileAccess.get_file_as_bytes(Depot6HallSkin.TEX + n + ".png"))
		img.convert(Image.FORMAT_RGBA8)
		var seen := {}
		for d in img.get_data().to_int32_array():
			seen[d] = true
		var bad := 0
		for d: int in seen:
			bad += 0 if pal.has(Color8(d & 255, (d >> 8) & 255, (d >> 16) & 255).to_rgba32()) else 1
		_check(bad == 0 and seen.size() <= 24 and maxi(img.get_width(), img.get_height()) <= 512, "%s: %d colours, %d outside the palette" % [n, seen.size(), bad])
