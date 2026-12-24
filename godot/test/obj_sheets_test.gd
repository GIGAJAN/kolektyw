# Photo look of the hall props (#499, #648): pictures small and in palette colours, numbers whole, no two props worn alike, faces
# measured the right way round, and on the real map nothing left of the old painted atlas and no flat colour on a hall prop.
#   godot --headless --path godot -s res://test/obj_sheets_test.gd
# Prints "OBJ_SHEETS OK" (exit 0) or "OBJ_SHEETS FAIL: <reason>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const KINDS := ["drum", "bench", "shelf", "wheelset", "bogie", "jack", "trestle", "sandbox", "trolley", "compressor", "cart", "stepladder", "pallet", "bottle", "cans", "heap", "hose", "pool"]
const MAX_COLOURS := 24
const TRACKS := [35.0, 42.0, 49.0, 60.5, 67.5]  # z; the rolling stock and the wires over them have their own tests
const NOT_PROPS := ["b8662e", "7a8785"]  # copper of the VL10's motor on its stand: belongs to the locomotive (vl10.json); lit glass of the working mercury lamps (#637): it glows, so no picture on it
const HALLS := [Rect2(-87.5, 31.9, 53.0, 20.0), Rect2(-87.5, 57.6, 53.0, 15.3)]  # wagon hall, loco hall (x, z)

var _fails: Array[String] = []
var _map: Node
var _frames := 0

func _initialize() -> void:
	root.get_node("Places").set("autostart", false)
	root.get_node("Menu").queue_free()
	var cfg := Depot6PropPhoto.cfg()
	_check_pictures(cfg)
	_check_numbers(cfg)
	_check_props()
	_check_variants()
	_map = (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(_map)

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames < 3:
		return false
	_check_flat_size()
	_check_map()
	if _fails.is_empty():
		print("OBJ_SHEETS OK")
	for f in _fails:
		print("OBJ_SHEETS FAIL: ", f)
	quit(0 if _fails.is_empty() else 1)
	return true

func _check_pictures(cfg: Dictionary) -> void:
	var allowed := {}
	var consts := (load("res://scripts/palette.gd") as GDScript).get_script_constant_map()
	for k in consts:
		if consts[k] is Color:
			allowed[(consts[k] as Color).to_html(false)] = true
	for f: String in cfg["pictures"]:
		var img := (load("res://textures/photo/%s.png" % f) as Texture2D).get_image()
		if img.get_width() != 512 or img.get_height() != 512:
			_fails.append("%s is %s, not 512 x 512" % [f, img.get_size()])
		if not img.has_mipmaps():
			_fails.append("%s has no mipmaps (it would shimmer)" % f)
		var seen := {}
		for y in 512:
			for x in 512:
				seen[img.get_pixel(x, y).to_html(false)] = true
		var alien := seen.keys().filter(func(c: String) -> bool: return not allowed.has(c))
		if seen.size() > MAX_COLOURS or not alien.is_empty():
			_fails.append("%s: %d colours, %d outside the palette" % [f, seen.size(), alien.size()])

func _check_numbers(cfg: Dictionary) -> void:
	var names: Array = cfg["pictures"]
	for want in [["rolling_steel", 0], ["rolling_black", 1], ["rolling_rust", 2], ["props_junk", 3], ["gallery_paper", 4]]:  # the shader calls these by number
		if names.find(want[0]) != want[1]:
			_fails.append("picture %s must stay number %d" % want)
	if (cfg["parts"] as Dictionary).size() > 64:
		_fails.append("more parts than the shader's arrays hold (64)")
	for p: String in cfg["parts"]:
		var d: Dictionary = cfg["parts"][p]
		if not names.has(d["pic"]) or not (cfg["draws"] as Array).has(d.get("draw", "plain")):
			_fails.append("part %s: unknown picture or draw" % p)
	for k: String in KINDS:
		for key: String in cfg["kinds"].get(k, {"": ""}):
			if not (cfg["parts"] as Dictionary).has(cfg["kinds"].get(k, {}).get(key, "")):
				_fails.append("kind %s: no part for '%s'" % [k, key])
	for table: Dictionary in [cfg["paintByColour"], cfg["paintByKind"]]:
		for k: String in table:
			for f: String in (table[k] if table[k] is Array else [table[k]]):
				if not names.has(f):
					_fails.append("paint %s: no picture %s" % [k, f])

func _make(list: Array) -> Depot6Merge:
	var defs: Dictionary = GameData.load_data("depot6/interiors")["defs"]
	var zone := Depot6Zone.new("obj_test", {"colors": {}}, 0.0)
	for p: Dictionary in list:
		Depot6HallParts.make(zone, p, defs, 0.0)
	return zone.merge

func _every_kind() -> Array:
	var out := []
	for k: String in KINDS:
		for ax in ["x", "z"]:
			var i := out.size()
			out.append({"k": k, "x": 3.0 + i * 5.0, "z": 7.0 + i * 2.0, "ax": ax, "cols": ["RUST", "PLASTER"], "pts": [[i, 0], [i + 2, 1], [i + 3, 3]]})
	return out

func _check_props() -> void:
	var m := _make(_every_kind())
	if m._b.size() != 1:
		_fails.append("props use %d materials, want the photo one only: %s" % [m._b.size(), m._b.keys()])
		return
	var b: Dictionary = m._b.values()[0]
	var v: PackedVector3Array = b["v"]
	var n: PackedVector3Array = b["n"]
	var fd: PackedFloat32Array = b["fd"]
	if fd.size() != v.size() * 4 or (b["uv"] as PackedVector2Array).size() != v.size() or (b["ft"] as PackedVector2Array).size() != v.size():
		_fails.append("face data does not match %d corners" % v.size())
		return
	var out_of := 0
	var bad_up := 0
	var bad_side := 0
	var stretched := 0
	for o in range(0, v.size(), 3):
		var t: Array[Vector2] = []
		for i in 3:
			var a := (o + i) * 4
			t.append(Vector2(fd[a], fd[a + 1]))
			if fd[a] < -1e-3 or fd[a + 1] < -1e-3 or fd[a] > fd[a + 2] + 1e-3 or fd[a + 1] > fd[a + 3] + 1e-3:
				out_of += 1
		for i in 3:
			var e := v[o + i] - v[o + (i + 1) % 3]
			var u := t[i] - t[(i + 1) % 3]
			if absf(e.length() - u.length()) > 2e-3:
				stretched += 1
			if absf(n[o].y) > 0.01:
				continue
			if absf(e.y) > 1e-4 and absf(e.y - u.y) > 1e-3 and absf(n[o].y) < 1e-3 and not _rolls(b, o):
				bad_up += 1
			var right := Vector3(n[o].z, 0, -n[o].x)
			if absf(e.dot(right)) > 1e-4 and absf(e.dot(right) - u.x) > 1e-3 and not _rolls(b, o):
				bad_side += 1
	for bad in [[out_of, "corners outside their face"], [stretched, "edges not in metres (stretched picture)"], [bad_up, "side edges upside down"], [bad_side, "side edges mirrored"]]:
		if bad[0] > 0:
			_fails.append("%d %s" % bad)

# The tread of a wheel runs round the axle, so "up" on it is not up on the map.
func _rolls(b: Dictionary, o: int) -> bool:
	return roundi((b["uv"] as PackedVector2Array)[o].x) in [Depot6PropPhoto.part("wheel_tread"), Depot6PropPhoto.part("hub")]

# Every copy in a row has its own wear, and the same place always the same one.
func _check_variants() -> void:
	for k: String in ["drum", "bench", "shelf", "wheelset", "bogie", "jack", "trestle", "sandbox", "trolley", "compressor", "cart"]:
		var seeds := {}
		for i in 6:
			var uv: PackedVector2Array = _make([{"k": k, "x": -57.0 + i * 0.66, "z": 72.1}])._b.values()[0]["uv"]
			seeds[uv[0].y] = true
		if seeds.size() < 5:
			_fails.append("6 x %s in a row: only %d kinds of wear" % [k, seeds.size()])
	var a: Dictionary = _make(_every_kind())._b.values()[0]
	var c: Dictionary = _make(_every_kind())._b.values()[0]
	for key in ["v", "n", "uv", "fd", "ft"]:
		if a[key] != c[key]:
			_fails.append("same props built twice gave different %s" % key)

# The size of a face picks its stains, so it must reach the pixels exact ("flat"): blended between the corners it carries rounding
# noise, and the stains of long plates (the 26 m deck of the transfer table) jumped with every step of the camera.
func _check_flat_size() -> void:
	var code := (load("res://shaders/prop_photo.gdshader") as Shader).code
	if not code.contains("varying flat vec2 face_size;") or not code.contains("vec2 full = face_size;"):
		_fails.append("prop_photo.gdshader: the face size must be a flat varying, else long plates flicker")

# The finished map: triangles in the halls between the floor and the roof that wear something flat, and any trace of the old atlas.
func _check_map() -> void:
	var photo := 0
	var old := 0
	var flat := {}
	for mi: MeshInstance3D in _map.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var mat := mi.get_active_material(s)
			if mat == null:
				continue
			var tris: int = (mi.mesh.surface_get_array_len(s) if mi.mesh is ArrayMesh else 0) / 3
			if mat == Depot6PropPhoto.material():
				photo += tris
				continue
			if mat is ShaderMaterial and (mat as ShaderMaterial).get_shader_parameter("base_tex") != null and (((mat as ShaderMaterial).get_shader_parameter("base_tex") as Texture2D).resource_path).contains("/obj/"):
				old += tris
			if not mi.has_meta("tris") or not (mat is StandardMaterial3D) or (mat as StandardMaterial3D).albedo_texture != null:
				continue  # only the merged boxes of the map; people, doors and rolling stock have their own tests
			var v: PackedVector3Array = mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
			for i in range(0, v.size(), 3):
				var c := mi.global_transform * ((v[i] + v[i + 1] + v[i + 2]) / 3.0)
				if TRACKS.any(func(z: float) -> bool: return absf(c.z - z) < 1.8):
					continue
				if c.y > 0.13 and c.y < 9.6 and HALLS.any(func(h: Rect2) -> bool: return h.grow(-0.25).has_point(Vector2(c.x, c.z))):
					var col := (mat as StandardMaterial3D).albedo_color.to_html(false)
					if NOT_PROPS.has(col):
						continue
					flat[col] = [int(flat.get(col, [0])[0]) + 1, c.snapped(Vector3.ONE * 0.1), mi.get_path()]
	print("OBJ_SHEETS map: %d photo triangles, %d of the old atlas, flat in the halls: %s" % [photo, old, flat])
	if photo < 5000:
		_fails.append("only %d photo triangles on the map" % photo)
	if old > 0 or FileAccess.file_exists("res://materials/obj/hall_props.png"):
		_fails.append("the old painted atlas is still there (%d triangles)" % old)
	if not flat.is_empty():
		_fails.append("flat colours inside the halls (colour: [triangles, one place, mesh]): %s" % flat)
