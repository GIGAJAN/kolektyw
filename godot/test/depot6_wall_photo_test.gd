# Brick walls from our own photos (#660, #691): every outer brick wall carries the photo brick outside and none of the old, every wall gets
# its own size but the same recipe, grey brick and plaster walls (#714) share one material and a table of numbers, the pictures keep to the palette, and the wagon hall's west lamp has its hard shadow.
#   godot --headless --path godot -s res://test/depot6_wall_photo_test.gd      prints "DEPOT6_WALL_PHOTO OK"
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const OWN := ["along_z", "wall", "turn_m", "gable", "round_at", "holes", "hole_count", "lintel_h", "lintel_extra"]  # the only things a wall may set for itself

# Found in #714, older than the photo walls, left alone because it is geometry: a sliver of the office's gate wall (office.json solid "gate") ends in the plane of its south wall.
const KNOWN_OLD := {"biuro S": 1.0}  # m2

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
	var old := [Depot6Merge.material(WallPhoto.INSIDE)] + WallPhoto.INSIDES.values().map(func(n): return Depot6Merge.material(n))
	for n in map.find_children("*", "MeshInstance3D", true, false):
		var m := n as MeshInstance3D
		for s in (m.mesh.get_surface_count() if m.mesh != null else 0):
			var mat := m.get_active_material(s) as ShaderMaterial
			if mat == null:
				continue
			var common := mat == WallPhoto.material(WallPhoto.SHARED)
			var kind := "photo" if common or mat.shader == WallPhoto.SHADER else ("old" if old.has(mat) else "")
			if kind == "":
				continue
			if kind == "photo" and not common:
				mats[mat] = true
			var a := m.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var nn: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
			for i in range(0, v.size() if a[Mesh.ARRAY_INDEX] == null else 0, 3):
				tri[kind].append([m.global_position + (v[i] + v[i + 1] + v[i + 2]) / 3.0, nn[i], (v[i + 1] - v[i]).cross(v[i + 2] - v[i]).length() * 0.5])
	var shown := WallPhoto.walls.filter(func(w): return w["side"] != "")
	var skip: Array = GameData.load_data("wall_photo")["skip"]
	var total := 0.0
	var numbers := (WallPhoto.material(WallPhoto.SHARED).get_shader_parameter("sheet") as Texture2D).get_image()
	var grey := 0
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
					if kind == "old" and OS.get_cmdline_user_args().has("where"):
						print("OLD %s at %s" % [w["id"], p])
		var holes := 0.0
		var columns := {}  # Depot6Zone cuts one tall hole per column of windows, so the wall between two floors' windows is missing (office, known)
		for h: Vector4 in w["holes"].slice(0, w["cut"] if w["mat"] == WallPhoto.SHARED else 99):
			var k := snappedf(h.x, 0.01)
			var c: Vector4 = columns.get(k, h)
			columns[k] = Vector4(h.x, h.y, minf(c.z, h.z), maxf(c.w, h.w))
		for h: Vector4 in columns.values():
			holes += (h.y - h.x) * (minf(h.w, w["h"]) - h.z)
		var want: float = (float(w["a1"]) - float(w["a0"])) * (float(w["h"]) - float(w["from"])) - holes
		total += m2["photo"]
		if Depot6Skins.drawn(String(w["id"]), map.cfg, w["side"], w["c"]):  # its outside is a baked shape (#804): a box left in the same plane would flicker through it
			_check(m2["photo"] + m2["old"] < 0.01, "%s %s %.0f..%.0f: %.1f m2 of the old wall in the plane of the baked shape" % [w["id"], w["side"], w["a0"], w["a1"], m2["photo"] + m2["old"]])
			continue
		_check(m2["photo"] > want * 0.95, "%s %s %.0f..%.0f: %.0f m2 of photo brick, want %.0f" % [w["id"], w["side"], w["a0"], w["a1"], m2["photo"], want])
		_check(m2["old"] < maxf(0.01, KNOWN_OLD.get("%s %s" % [w["id"], w["side"]], 0.0)), "%s %s %.0f..%.0f: %.1f m2 of the old brick still outside" % [w["id"], w["side"], w["a0"], w["a1"], m2["old"]])
	for r: Dictionary in Depot6Facade.records:
		if r["color"] in ["brick", "silicate", "plaster"] and not skip.has([r["id"], r["side"]]):
			_check(shown.any(func(w): return w["id"] == r["id"] and w["side"] == r["side"] and is_equal_approx(w["a0"], r["a0"])), "%s %s keeps the old brick" % [r["id"], r["side"]])
	print("%d outer brick walls use the recipe, %.0f m2, %d materials" % [shown.size(), total, mats.size()])
	for w: Dictionary in shown:
		if w["mat"] == WallPhoto.SHARED:
			grey += 1
			var a := numbers.get_pixel(0, w["row"])
			var b := numbers.get_pixel(1, w["row"])
			_check(is_equal_approx(a.a, w["h"]) and is_equal_approx(a.b, w["from"]) and is_equal_approx(b.r, w["turn"]) and b.g == WallPhoto.KINDS.get(w["color"], WallPhoto.RED) and int(b.a) == (w["holes"] as Array).size(),
				"%s %s: wrong numbers in the table" % [w["id"], w["side"]])
	# a building named in "tidy" is cleaner on all its walls, every other one keeps the usual dirt
	var tidy: Dictionary = GameData.load_data("wall_photo")["tidy"]
	for id: String in tidy:
		_check(shown.any(func(w): return w["id"] == id and w["mat"] == WallPhoto.SHARED), "tidy: no grey brick or plaster building '%s'" % id)
	for w: Dictionary in shown:
		if w["mat"] == WallPhoto.SHARED:
			_check(is_equal_approx(numbers.get_pixel(2, w["row"]).a, float(tidy.get(w["id"], 0.0))), "%s %s: wrong tidy number in the table" % [w["id"], w["side"]])
	print("%d of them share one material (grey brick and plaster)" % grey)
	_check(grey >= 55, "too few grey brick and plaster walls: %d" % grey)
	_check(shown.size() - grey >= 45, "too few photo walls: %d" % shown.size())
	# the bricks run round the corners of a house: both walls count the same metres where they meet
	var met := 0
	for w: Dictionary in shown:
		for q: Dictionary in shown:
			if w["id"] == q["id"] and w["h"] == q["h"] and w["from"] == 0.0 and q["from"] == 0.0 and w["side"] in ["W", "N"] and q["side"] in (["S", "N"] if w["side"] == "W" else ["E"]):
				var p := Vector2(w["c"], q["c"]) if w["side"] == "W" else Vector2(q["c"], w["c"])  # x, z of the corner
				var in_w: float = p.y if w["side"] == "W" else p.x
				var in_q: float = p.x if q["side"] in ["S", "N"] else p.y
				var end_w := "a0" if w["side"] == "W" and q["side"] == "S" else "a1"  # outer corners only: at an inner one nobody sees the bond break
				var end_q := "a0" if w["side"] == "W" else "a1"
				if absf(in_w - w[end_w]) < 0.01 and absf(in_q - q[end_q]) < 0.01:
					met += 1
					_check(absf(_count(w, p) - _count(q, p)) < 0.01, "%s: bricks break at the corner %s" % [w["id"], p])
	_check(met >= 12, "only %d corners checked" % met)
	_inner_corners(map)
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

# Where a house has an inner corner you must not see out between the two walls (material store, #811): a line from the room through the
# corner has to meet a face that looks into the room, and before the corner: a post as thick as the walls fills it, solid too (#938).
func _inner_corners(map: Node) -> void:
	var lines := {}  # corner -> [start, direction, house, closed]
	for w: Dictionary in WallPhoto.walls:
		for end: String in ["a0", "a1"]:
			if not w.get("inner" + end[1], false) or w["from"] > 0.0:
				continue
			var along_z: bool = w["side"] in ["W", "E"]
			var out := 1.0 if w["side"] in ["E", "N"] else -1.0
			var on := 1.0 if end == "a1" else -1.0  # past the end of this wall is the room
			var corner := Vector3(w["c"], 1.5, w[end]) if along_z else Vector3(w[end], 1.5, w["c"])
			var dir := (Vector3(out, 0.0, -on) if along_z else Vector3(-on, 0.0, out)).normalized()
			lines["%s %s" % [w["id"], corner.snappedf(0.01)]] = [corner - dir, dir * 0.8, false]
	for n in map.find_children("*", "MeshInstance3D", true, false):
		var m := n as MeshInstance3D
		if m.mesh == null:
			continue
		var box := (m.global_transform * m.get_aabb()).grow(0.01)
		var near := lines.values().filter(func(l: Array) -> bool: return not l[2] and box.intersects_segment(l[0], l[0] + l[1]))
		if near.is_empty():
			continue
		var f := m.mesh.get_faces()
		for i in range(0, f.size(), 3):
			var a := m.global_transform * f[i]
			var b := m.global_transform * f[i + 1]
			var c := m.global_transform * f[i + 2]
			for l: Array in near:
				if (c - a).cross(b - a).dot(l[1]) < 0.0 and Geometry3D.segment_intersects_triangle(l[0], l[0] + l[1], a, b, c) != null:
					l[2] = true
	var space := (map as Node3D).get_world_3d().direct_space_state
	for k: String in lines:
		var q := PhysicsRayQueryParameters3D.create(lines[k][0], lines[k][0] + lines[k][1])
		_check(not space.intersect_ray(q).is_empty(), "%s: you can walk into the wall at the inner corner" % k)
		_check(lines[k][2], "%s: the inner corner is not filled" % k)
	print("%d inner corners closed" % lines.values().filter(func(l: Array) -> bool: return l[2]).size())
	_check(lines.size() >= 12, "only %d inner corners found" % lines.size())

# Metres counted by the shader at a corner (x, z), see turn_m in shaders/wall_photo.gdshader.
func _count(w: Dictionary, p: Vector2) -> float:
	var turn: float = w["turn"]
	return p.x + p.y if turn < -999.0 else 2.0 * turn - p.x - p.y

func _pictures() -> void:
	var pal := {}
	for v in (Palette.new().get_script() as GDScript).get_script_constant_map().values():
		if v is Color:
			pal[(v as Color).to_rgba32()] = true
	for n: String in WallPhoto.STATES.map(func(s): return "wall_brick_" + s) + WallPhoto.STATES.map(func(s): return "wall_grey_" + s) + ["roof_tar", "shed_boards"]:
		var img := Image.new()
		img.load_png_from_buffer(FileAccess.get_file_as_bytes(WallPhoto.TEX + n + ".png"))
		img.convert(Image.FORMAT_RGBA8)
		var data := img.get_data().to_int32_array()
		var seen := {}
		for d in data:
			seen[d] = true
		var bad := 0
		for d: int in seen:
			var c := Color8(d & 255, (d >> 8) & 255, (d >> 16) & 255)
			bad += 0 if pal.has(c.to_rgba32()) else 1
		_check(bad == 0 and seen.size() <= 24 and maxi(img.get_width(), img.get_height()) <= 512, "%s: %d colours, %d outside the palette" % [n, seen.size(), bad])
