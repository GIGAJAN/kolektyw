# Photo surfaces inside the wagon hall (#698), the loco hall and the workshops (#648) of depot 6: every surface is there and big enough, nothing of the old materials is left in
# its place, no triangle got lost, and the pictures keep to the palette.
#   godot --headless --path godot -s res://test/depot6_hall_skin_test.gd      prints "DEPOT6_HALL_SKIN OK"
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
# Material -> smallest area (m2) and number of meshes; measured: a little above these. The loco hall lies under the wagon hall's roof strip
# (hall_roof); the back wall of the workshops stands in the cell zone, the other walls in the hall zone (war_wall: 2 meshes).
const MIN_M2 := {"hall_floor": 850.0, "hall_wall": 700.0, "hall_column": 80.0, "hall_pit": 250.0, "hall_roof": 2500.0,
	"lok_floor": 850.0, "lok_wall": 670.0, "lok_column": 325.0, "lok_pit": 600.0,
	"war_floor": 700.0, "war_wall": 830.0, "war_roof": 1160.0}
const MESHES := {"war_wall": 2}
const WAGON_M2 := {"hall_floor": 1101.3, "hall_wall": 1188.9, "hall_column": 218.9, "hall_pit": 911.5, "hall_roof": 3100.9}  # as in #698: other halls must not take from it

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
	var old_floor := {}  # hall id -> m2 of a floor that is not its photo floor, seen from above
	var rooms := {}
	for d in Depot6HallSkin.halls():
		rooms[d["id"]] = Depot6HallSkin._rect(d).grow(-0.01)  # the neighbours' floor edges stand on the border
	for m: MeshInstance3D in map.find_children("*", "MeshInstance3D", true, false):
		if m.mesh == null or m.mesh.get_surface_count() == 0:
			continue
		var mat := m.get_active_material(0)
		var path := mat.resource_path if mat != null else ""
		var what := path.get_file().get_basename() if MIN_M2.has(path.get_file().get_basename()) else ""
		if what == "" and not path.contains("js/js_floor") and not path.contains("js/js_concrete"):
			continue
		var a := m.mesh.surface_get_arrays(0)
		if a[Mesh.ARRAY_INDEX] != null:  # an old model, not a box of the builder
			continue
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		for i in range(0, v.size(), 3):
			var m2 := (v[i + 1] - v[i]).cross(v[i + 2] - v[i]).length() * 0.5
			var c := m.global_position + (v[i] + v[i + 1] + v[i + 2]) / 3.0
			if what != "":
				area[what] = float(area.get(what, 0.0)) + m2
			elif absf(c.y - 0.1) < 0.005 and (a[Mesh.ARRAY_NORMAL] as PackedVector3Array)[i].y > 0.9:
				for id: String in rooms:
					if (rooms[id] as Rect2).has_point(Vector2(c.x, c.z)):
						old_floor[id] = float(old_floor.get(id, 0.0)) + m2
		if what != "":
			meshes[what] = int(meshes.get(what, 0)) + 1
			for u in (mat as ShaderMaterial).shader.get_shader_uniform_list():
				var t: Variant = (mat as ShaderMaterial).get_shader_parameter(u["name"])
				if t is Array:
					_check(not (t as Array).has(null), "%s lacks a picture in %s" % [what, u["name"]])
	for what: String in MIN_M2:
		print("%s: %.1f m2 in %d mesh" % [what, area.get(what, 0.0), meshes.get(what, 0)])
		_check(float(area.get(what, 0.0)) > float(MIN_M2[what]) and meshes.get(what, 0) == int(MESHES.get(what, 1)), "surface '%s' is missing or cut up" % what)
	for id: String in rooms:
		print("%s: %.2f m2 of the old floor left" % [id, old_floor.get(id, 0.0)])
		_check(float(old_floor.get(id, 0.0)) < 0.01, "%.1f m2 of the old floor left in %s" % [old_floor.get(id, 0.0), id])
	for what: String in WAGON_M2:
		_check(absf(float(area.get(what, 0.0)) - float(WAGON_M2[what])) < 0.5, "the wagon hall changed: %s %.1f m2, was %.1f" % [what, area.get(what, 0.0), WAGON_M2[what]])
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
	var moved := Depot6HallSkin._move(zone, Depot6HallSkin.halls()[0], "floor", func(c: Vector3, _n: Vector3) -> bool: return c.x > -75.0)
	_check(moved == 10 and _tris(zone) == before, "moved %d triangles (want 10), %d before, %d after" % [moved, before, _tris(zone)])

	# Cutting a box along a line keeps its area and its corners' data, and leaves no triangle across the line.
	zone = Depot6Zone.new("t", GameData.load_data("depot6/shells"), 40.0)
	zone.merge.box(-90.0, -80.0, 0.0, 3.0, 40.0, 60.0, "js:js_brick_red")
	var area := _area(zone)
	before = _tris(zone)
	Depot6HallSkin._cut(zone, ["js:js_brick_red"], 47.0, func(_c: Vector3, _n: Vector3) -> bool: return true)
	var across := 0
	for b: Dictionary in zone.merge._b.values():
		var v: PackedVector3Array = b["v"]
		_check((b["n"] as PackedVector3Array).size() == v.size() and (not b.has("uv2") or (b["uv2"] as PackedVector2Array).size() == v.size()), "a cut left corners without data")
		for i in range(0, v.size(), 3):
			var lo := minf(minf(v[i].z, v[i + 1].z), v[i + 2].z)
			var hi := maxf(maxf(v[i].z, v[i + 1].z), v[i + 2].z)
			across += 1 if lo < 46.999 and hi > 47.001 else 0
			_check((v[i + 1] - v[i]).cross(v[i + 2] - v[i]).dot(b["n"][i]) < 0.0, "a cut turned a triangle round")
	_check(absf(_area(zone) - area) < 0.01 and _tris(zone) > before and across == 0, "cut: %.2f m2, was %.2f, %d triangles still across" % [_area(zone), area, across])

func _area(zone: Depot6Zone) -> float:
	var sum := 0.0
	for b: Dictionary in zone.merge._b.values():
		var v: PackedVector3Array = b["v"]
		for i in range(0, v.size(), 3):
			sum += (v[i + 1] - v[i]).cross(v[i + 2] - v[i]).length() * 0.5
	return sum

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
