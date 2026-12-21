# Second comparison sheet (#648): the depot platform with textures from our own photos in 4 lamp moods
# (needs a real window, NOT --headless):
#   godot --path godot -s res://tools/look_compare_moods.gd
# Same two cameras and picture settings as tools/look_compare.gd (variant B's picture, C's shadows, no wobble).
# Writes docs/img/look_compare2/: view1_1.png ... sheet_view2.png and before_after_view2.png (mood 1, old | photo).
# Everything is changed at runtime in this script only; the game itself stays as it is.
extends "res://tools/look_compare.gd"

const PHOTO := preload("res://shaders/look_compare_photo.gdshader")
const DIR := "res://../docs/img/look_compare2/"
const TEX := "res://textures/photo/"
const NAMES := {"1": "SODOWA", "2": "RTECIOWA", "3": "JEDNA ZAROWKA", "4": "CIEPLO-ZIMNO"}
const BRICK_MESHES := ["Mesh176", "Mesh177"]
const CONCRETE_MESHES := ["Mesh76", "Mesh169"]
const MOON := 0.15
const LAYER_WINDOW := 1 << 18  # meshes that cut the light from the window
# lamps: energy per LAMPS entry (0 = dead)
const MOODS := {
	"1": {"color": Palette.SODIUM_LAMP, "energy": [3.2, 3.2, 3.2], "range": 10.0, "angle": 62.0, "atten": 1.0, "moon": MOON},
	"2": {"color": Palette.MERCURY_LAMP, "energy": [4.2, 4.2, 4.2], "range": 10.0, "angle": 66.0, "atten": 0.7, "moon": MOON},
	"3": {"color": Palette.TORCH_BULB, "energy": [1.6, 0.0, 0.0], "range": 6.0, "angle": 62.0, "atten": 1.0, "moon": 0.05, "fog_end": 35.0},
	"4": {"color": Palette.SODIUM_LAMP, "energy": [2.4, 0.0, 0.0], "range": 7.0, "angle": 50.0, "atten": 1.2, "moon": 0.08, "window": 6.0},
}
# The big front window (glass x 5.3..8.8, y 1.35..2.95, wall face z -5) and the light behind it.
const WINDOW := Rect2(5.3, 1.35, 3.5, 1.6)
const WINDOW_LIGHT := Vector3(7.6, 4.3, -6.9)

var _lamps: Array[SpotLight3D] = []
var _glass: Array[MeshInstance3D] = []
var _window: Array[Node3D] = []
var _photo: Array = []  # [mesh node, material]
var _fog_end := 0.0

func _initialize() -> void:
	super()
	_jobs = [[1, "old"]]
	for v: String in MOODS:
		for i in VIEWS.size():
			_jobs.append([i, v])

func _apply_variant(v: String) -> void:
	if v == _applied:
		return
	if _applied == "":
		_picture()
		_stage()
	_applied = v
	for p: Array in _photo:
		(p[0] as MeshInstance3D).material_override = null if v == "old" else p[1]
	_mood(MOODS["1" if v == "old" else v])

# Everything the moods share: shadows, lamps, glass, window, photo materials.
func _stage() -> void:
	RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_HARD)
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_HARD)
	var env := (_scene.get_node("WorldEnvironment") as WorldEnvironment).environment
	env.ambient_light_energy = AMBIENT
	_fog_end = env.fog_depth_end
	(_scene.get_node("Lights/Directional01") as DirectionalLight3D).shadow_enabled = true
	(_scene.get_node("Look/station/Mesh86") as Node3D).visible = false
	for p: Vector3 in LAMPS:
		var l := _spot(p, ~LAYER_WINDOW)
		l.rotation.x = -PI / 2.0
		_lamps.append(l)
	_split_glass()
	_build_window()
	for m: String in BRICK_MESHES + CONCRETE_MESHES:
		var mat := ShaderMaterial.new()
		mat.shader = PHOTO
		mat.set_shader_parameter("kind", 0 if m in BRICK_MESHES else 1)
		mat.set_shader_parameter("gable", load(TEX + "station_gable.png"))
		mat.set_shader_parameter("steps", load(TEX + "platform_steps.png"))
		mat.set_shader_parameter("front", _series("station_front_%d.png", 4))
		mat.set_shader_parameter("top", _series("platform_%d.png", 5))
		_photo.append([_scene.get_node("Look/station/" + m), mat])

func _series(pattern: String, n: int) -> Array:
	var out := []
	for i in n:
		out.append(load(TEX + pattern % i))
	return out

func _spot(at: Vector3, casters: int) -> SpotLight3D:
	var l := SpotLight3D.new()
	l.spot_angle_attenuation = 0.4
	l.shadow_enabled = true
	l.shadow_blur = 0.0
	l.light_size = 0.0
	l.shadow_caster_mask = casters
	_scene.add_child(l)
	l.global_position = at
	return l

func _mood(m: Dictionary) -> void:
	var env := (_scene.get_node("WorldEnvironment") as WorldEnvironment).environment
	env.fog_depth_end = m.get("fog_end", _fog_end)
	(_scene.get_node("Lights/Directional01") as DirectionalLight3D).light_energy = m["moon"]
	for i in _lamps.size():
		var l := _lamps[i]
		l.light_color = m["color"]
		l.light_energy = m["energy"][i]
		l.visible = l.light_energy > 0.0
		l.spot_range = m["range"]
		l.spot_angle = m["angle"]
		l.spot_attenuation = m["atten"]
		var g := StandardMaterial3D.new()
		g.albedo_color = m["color"] if l.visible else Palette.CAB_GLASS
		g.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if l.visible else BaseMaterial3D.SHADING_MODE_PER_PIXEL
		_glass[i].material_override = g
	for n in _window:
		n.visible = m.has("window")
		if n is SpotLight3D:
			(n as SpotLight3D).light_energy = m.get("window", 0.0)

# The glass of all three lamps is one mesh: cut it up so that single lamps can be dead.
func _split_glass() -> void:
	var src := _scene.get_node("Look/station/Mesh85") as MeshInstance3D
	var flat := SurfaceTool.new()
	flat.create_from(src.mesh, 0)
	flat.deindex()
	var pos: PackedVector3Array = flat.commit_to_arrays()[Mesh.ARRAY_VERTEX]
	for p: Vector3 in LAMPS:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in pos.size():
			if absf((src.global_transform * pos[i - i % 3]).x - p.x) < 1.5:
				st.add_vertex(pos[i])
		st.generate_normals()
		var m := MeshInstance3D.new()
		m.mesh = st.commit()
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		src.get_parent().add_child(m)
		m.global_transform = src.global_transform
		_glass.append(m)
	src.visible = false

# The depot's window is only a pane on a solid wall, so the light behind it gets its own invisible wall with a hole:
# that one, the bench and the posts throw its shadows, the real wall is left out (shadow_caster_mask).
func _build_window() -> void:
	var l := _spot(WINDOW_LIGHT, LAYER_WINDOW)
	l.light_color = Palette.DAYLIGHT_COLD
	l.spot_range = 12.0
	l.spot_angle = 60.0
	l.spot_attenuation = 0.6
	l.look_at(Vector3(7.05, 0.76, -3.2))
	_window.append(l)
	var a := WINDOW.position
	var b := WINDOW.end
	var bars := [
		Rect2(a.x - 6, a.y - 4, 6, 9), Rect2(b.x, a.y - 4, 6, 9), Rect2(a.x, a.y - 4, 3.5, 4), Rect2(a.x, b.y, 3.5, 4),
	]
	for i in range(1, 4):  # sashes and one cross bar, as wide as they must be to survive 320 lines
		bars.append(Rect2(a.x + 3.5 * i / 4.0 - 0.05, a.y, 0.10, 1.6))
	bars.append(Rect2(a.x, a.y + 1.0, 3.5, 0.10))
	for r: Rect2 in bars:
		var box := BoxMesh.new()
		box.size = Vector3(r.size.x, r.size.y, 0.06)
		var m := MeshInstance3D.new()
		m.mesh = box
		m.layers = LAYER_WINDOW
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		_scene.add_child(m)
		m.global_position = Vector3(r.get_center().x, r.get_center().y, -5.0)
		_window.append(m)
	# Lit pane in front of the dark one: the same dirty glass picture, glowing.
	var glow := StandardMaterial3D.new()
	var old := (_scene.get_node("Look/station/Mesh182") as MeshInstance3D).get_active_material(0) as StandardMaterial3D
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Palette.GLASS_BLOCK
	glow.albedo_texture = old.albedo_texture
	glow.texture_filter = old.texture_filter
	glow.uv1_triplanar = true
	glow.uv1_world_triplanar = true
	glow.uv1_scale = old.uv1_scale
	var pane := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = WINDOW.size
	pane.mesh = q
	pane.material_override = glow
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_scene.add_child(pane)
	pane.global_position = Vector3(WINDOW.get_center().x, WINDOW.get_center().y, -4.925)
	_window.append(pane)
	# Everything standing between the window and the platform edge throws a shadow, except the house itself.
	var zone := AABB(Vector3(1.5, 0.9, -4.85), Vector3(12.0, 2.5, 3.2))
	for n in _scene.get_node("Look").find_children("*", "MeshInstance3D", true, false):
		var m := n as MeshInstance3D
		if m.mesh == null:
			continue
		var box := m.global_transform * m.get_aabb()
		if box.intersects(zone) and not box.has_point(Vector3(7.0, 3.6, -5.1)) and box.size.z < 4.0:
			m.layers |= LAYER_WINDOW

func _finish() -> void:
	var dir := ProjectSettings.globalize_path(DIR)
	DirAccess.make_dir_recursive_absolute(dir)
	for i in VIEWS.size():
		var sheet := Image.create_empty(SIZE.x * 2, SIZE.y * 2, false, Image.FORMAT_RGB8)
		var k := 0
		for v: String in MOODS:
			var img: Image = _shots["view%d_%s" % [i + 1, v]]
			img.save_png(dir + "view%d_%s.png" % [i + 1, v])
			var at := Vector2i((k % 2) * SIZE.x, (k / 2) * SIZE.y)
			sheet.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), at)
			_label(sheet, v, NAMES[v], at + Vector2i(40, 40))
			print("SHOT view%d_%s %s black=%.0f%%" % [i + 1, v, img.get_size(), _black(img) * 100.0])
			k += 1
		sheet.save_png(dir + "sheet_view%d.png" % (i + 1))
	var both := Image.create_empty(SIZE.x * 2, SIZE.y, false, Image.FORMAT_RGB8)
	both.blit_rect(_shots["view2_old"], Rect2i(Vector2i.ZERO, SIZE), Vector2i.ZERO)
	both.blit_rect(_shots["view2_1"], Rect2i(Vector2i.ZERO, SIZE), Vector2i(SIZE.x, 0))
	_label(both, "", "DZIS", Vector2i(40, 40))
	_label(both, "", "ZE ZDJEC", Vector2i(SIZE.x + 40, 40))
	both.save_png(dir + "before_after_view2.png")
	print("LOOK MOODS OK")

# Big digit and a smaller name on a dark plate, from a 5x7 grid (no font needed; Polish letters without their marks).
func _label(img: Image, digit: String, text: String, at: Vector2i) -> void:
	const G := {
		"1": "00100 01100 00100 00100 00100 00100 01110", "2": "01110 10001 00001 00110 01000 10000 11111",
		"3": "11110 00001 00001 01110 00001 00001 11110", "4": "00010 00110 01010 10010 11111 00010 00010",
		"A": "01110 10001 10001 11111 10001 10001 10001", "C": "01111 10000 10000 10000 10000 10000 01111",
		"D": "11110 10001 10001 10001 10001 10001 11110", "E": "11111 10000 10000 11110 10000 10000 11111",
		"I": "01110 00100 00100 00100 00100 00100 01110", "J": "00111 00010 00010 00010 00010 10010 01100",
		"K": "10001 10010 10100 11000 10100 10010 10001", "L": "10000 10000 10000 10000 10000 10000 11111",
		"M": "10001 11011 10101 10101 10001 10001 10001", "N": "10001 11001 10101 10011 10001 10001 10001",
		"O": "01110 10001 10001 10001 10001 10001 01110", "P": "11110 10001 10001 11110 10000 10000 10000",
		"R": "11110 10001 10001 11110 10100 10010 10001", "S": "01111 10000 10000 01110 00001 00001 11110",
		"T": "11111 00100 00100 00100 00100 00100 00100", "W": "10001 10001 10001 10101 10101 11011 10001",
		"Z": "11111 00001 00010 00100 01000 10000 11111", "-": "00000 00000 00000 11111 00000 00000 00000",
	}
	var big := 22 if digit != "" else 0
	var px := 6 if digit != "" else 9
	var w := 7 * big + (text.length() * 6 + 3) * px
	img.fill_rect(Rect2i(at, Vector2i(w, 9 * 22 if digit != "" else 11 * px)), Palette.NEAR_BLACK)
	var put := func(ch: String, p: Vector2i, s: int) -> void:
		var rows := (G.get(ch, "") as String).split(" ", false)
		for y in rows.size():
			for x in 5:
				if rows[y][x] == "1":
					img.fill_rect(Rect2i(p + Vector2i(x, y) * s, Vector2i(s, s)), Palette.TEXT_PAPER)
	if digit != "":
		put.call(digit, at + Vector2i(big, big), big)
	for i in text.length():
		put.call(text[i], at + Vector2i(7 * big + px * 2 + i * 6 * px, 78 if digit != "" else 2 * px), px)
