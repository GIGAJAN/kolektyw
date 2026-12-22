# Brick walls from our own photos (#660, #691): every outer brick wall carries the photo brick outside and none of the old, every wall gets
# its own size but the same recipe, the pictures keep to the palette, and the wagon hall's west lamp has its hard shadow.
#   godot --headless --path godot -s res://test/depot6_wall_photo_test.gd      prints "DEPOT6_WALL_PHOTO OK"
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const OWN := ["along_z", "wall", "turn_m", "gable", "round_at", "holes", "hole_count", "lintel_h", "lintel_extra"]  # the only things a wall may set for itself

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
	# every wall face that looks outside, and the bricks that lie in its plane
	var tri := {"photo": [], "old": []}  # [centre, normal, m2]
	var mats := {}
	for n in map.find_children("*", "MeshInstance3D", true, false):
		var m := n as MeshInstance3D
		for s in (m.mesh.get_surface_count() if m.mesh != null else 0):
			var mat := m.get_active_material(s) as ShaderMaterial
			if mat == null:
				continue
			var kind := "photo" if mat.shader == WallPhoto.SHADER else ("old" if mat == Depot6Merge.material(WallPhoto.INSIDE) else "")
			if kind == "":
				continue
			if kind == "photo":
				mats[mat] = true
			var a := m.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var nn: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
			for i in range(0, v.size() if a[Mesh.ARRAY_INDEX] == null else 0, 3):
				tri[kind].append([m.global_position + (v[i] + v[i + 1] + v[i + 2]) / 3.0, nn[i], (v[i + 1] - v[i]).cross(v[i + 2] - v[i]).length() * 0.5])
	var shown := WallPhoto.walls.filter(func(w): return w["side"] != "")
	var skip: Array = GameData.load_data("wall_photo")["skip"]
	var total := 0.0
	for w: Dictionary in shown:
		var along_z: bool = w["side"] in ["W", "E"]
		var sg := 1.0 if w["side"] in ["E", "N"] else -1.0
		var m2 := {"photo": 0.0, "old": 0.0}
		for kind: String in tri:
			for t: Array in tri[kind]:
				var p: Vector3 = t[0]
				var u := p.z if along_z else p.x
				if u > w["a0"] and u < w["a1"] and p.y > w["from"] and p.y < w["h"] and absf((p.x if along_z else p.z) - float(w["face"])) < 0.01 and (t[1].x if along_z else t[1].z) * sg > 0.9:
					m2[kind] += t[2]
		var holes := 0.0
		for i in int((WallPhoto.material(w["mat"]).get_shader_parameter("hole_count"))):
			var h: Vector4 = WallPhoto.material(w["mat"]).get_shader_parameter("holes")[i]
			holes += (h.y - h.x) * (minf(h.w, w["h"]) - h.z)
		var want: float = (float(w["a1"]) - float(w["a0"])) * (float(w["h"]) - float(w["from"])) - holes
		total += m2["photo"]
		_check(m2["photo"] > want * 0.95, "%s %s %.0f..%.0f: %.0f m2 of photo brick, want %.0f" % [w["id"], w["side"], w["a0"], w["a1"], m2["photo"], want])
		_check(m2["old"] < 0.01, "%s %s %.0f..%.0f: %.1f m2 of the old brick still outside" % [w["id"], w["side"], w["a0"], w["a1"], m2["old"]])
	for r: Dictionary in Depot6Facade.records:
		if r["color"] == "brick" and not skip.has([r["id"], r["side"]]):
			_check(shown.any(func(w): return w["id"] == r["id"] and w["side"] == r["side"] and is_equal_approx(w["a0"], r["a0"])), "%s %s keeps the old brick" % [r["id"], r["side"]])
	print("%d outer brick walls use the recipe, %.0f m2, %d materials" % [shown.size(), total, mats.size()])
	_check(shown.size() >= 45, "too few photo walls: %d" % shown.size())
	# the bricks run round the corners of a house: both walls count the same metres where they meet
	var met := 0
	for w: Dictionary in shown:
		for q: Dictionary in shown:
			if w["id"] == q["id"] and w["h"] == q["h"] and w["from"] == 0.0 and q["from"] == 0.0 and w["side"] in ["W", "N"] and q["side"] in (["S", "N"] if w["side"] == "W" else ["E"]):
				var p := Vector2(w["c"], q["c"]) if w["side"] == "W" else Vector2(q["c"], w["c"])  # x, z of the corner
				var in_w: float = p.y if w["side"] == "W" else p.x
				var in_q: float = p.x if q["side"] in ["S", "N"] else p.y
				if minf(absf(in_w - w["a0"]), absf(in_w - w["a1"])) < 0.01 and minf(absf(in_q - q["a0"]), absf(in_q - q["a1"])) < 0.01:
					met += 1
					_check(absf(_count(w, p) - _count(q, p)) < 0.01, "%s: bricks break at the corner %s" % [w["id"], p])
	_check(met >= 12, "only %d corners checked" % met)
	var first: ShaderMaterial = null
	for mat: ShaderMaterial in mats:
		_check(not (mat.get_shader_parameter("bricks") as Array).has(null) and mat.get_shader_parameter("masks") != null, "a photo wall lacks a picture")
		if first == null and not mat.has_meta("grey"):
			first = mat
	for mat: ShaderMaterial in mats:
		for u in WallPhoto.SHADER.get_shader_uniform_list():
			var id := String(u["name"])
			if not id in OWN and not (id == "bricks" and mat.has_meta("grey")):  # the weigher's hut: the same recipe in grey silicate (#713)
				_check(mat.get_shader_parameter(id) == first.get_shader_parameter(id), "walls differ in '%s': the recipe must be the same for all" % id)
	var lamps := map.find_children("*", "SpotLight3D", true, false).filter(func(l): return l.has_meta("cobra") and l.shadow_enabled and l.global_position.x < -88.0 and absf(l.global_position.z - 42.0) < 0.1)
	_check(lamps.size() == 1, "%d shadowed lamps on the wagon hall's west gable (want 1)" % lamps.size())
	for l: SpotLight3D in lamps:
		_check(is_equal_approx(l.light_energy, 5.0) and is_equal_approx(l.spot_range, 10.5) and l.shadow_blur == 0.0, "the lamp lost its numbers (lamps.json light)")
		_check((-l.global_basis.z).x > 0.4, "the lamp is not tilted towards its wall")
	map.queue_free()
	await process_frame
	print("DEPOT6_WALL_PHOTO OK" if _fails == 0 else "DEPOT6_WALL_PHOTO FAIL: %d" % _fails)
	quit(0 if _fails == 0 else 1)

# Metres counted by the shader at a corner (x, z), see turn_m in shaders/wall_photo.gdshader.
func _count(w: Dictionary, p: Vector2) -> float:
	var turn: float = WallPhoto.material(w["mat"]).get_shader_parameter("turn_m")
	return p.x + p.y if turn < -999.0 else 2.0 * turn - p.x - p.y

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
