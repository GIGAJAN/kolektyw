# NO LONGER RUNS: it renders the old depot scene (scenes/places/depot.tscn), removed in #667. Kept as the record of how
# the look was chosen (look_compare_moods.gd extends it and stops working with it); point it at depot6.tscn with new cameras to use it again.
# Comparison sheet for choosing the look of the picture (needs a real window, NOT --headless):
#   godot --path godot -s res://tools/look_compare.gd [-- check]
# Renders 2 fixed views of the depot in 4 variants into docs/img/look_compare/ (view1_A.png ... sheet_view2.png).
# Everything is changed at runtime, in this script only: the game itself stays as it is.
#   A = the game as it is now
#   B = A + small picture 320 lines, 20 colour levels, dither 0.8
#   C = B + dark ambient, weak moon, real lamp light with hard shadows instead of the painted light pools
#   D = C + PS1 wobble (vertices on a 320x240 grid, affine textures; shaders/look_compare_ps1.gdshader)
# "check": also renders D with the wobble off and prints how far it is from C (proves the material copies are faithful).
extends SceneTree

const Palette := preload("res://scripts/palette.gd")
const PS1 := preload("res://shaders/look_compare_ps1.gdshader")
const OUT := "res://../docs/img/look_compare/"
const SIZE := Vector2i(1920, 1080)

# [eye position, yaw, pitch, hand torch on]. Torch off: the comparison is about the light of the place itself.
const VIEWS := [
	[Vector3(21.5, 1.7, 0.4), 72.0, 2.0, false],   # along the track and the station wall, wagons on the left
	[Vector3(17.2, 2.5, -2.4), 54.0, -4.0, false],  # station brick wall, bench and lamp post, 4-6 m
]
const VARIANTS := ["A", "B", "C", "D"]

const LINES := 320
const LEVELS := 20.0
const DITHER := 0.8
const AMBIENT := 0.15
const MOON_ENERGY := 0.15
# The three real lamp posts on the platform (their glass is Look/station/Mesh85, bottom at 4.25 m).
const LAMPS := [Vector3(13.5, 4.15, -4.4), Vector3(-14.5, 4.15, -4.4), Vector3(-22.0, 4.15, -4.4)]
const LAMP_ENERGY := 3.2
const LAMP_RANGE := 10.0
const LAMP_ANGLE := 62.0
# D: textured faces near the cameras are cut until no edge is longer than this, as PS1 games did: affine mapping
# on one 50 m face smears the texture into stripes.
const MAX_EDGE := 2.0
const CUT_RADIUS := 25.0

var _scene: Node3D
var _frames := 0
var _jobs: Array = []   # [view index, variant]
var _shots := {}
var _swaps: Array = []  # [mesh node, surface, wobble material]
var _applied := ""
var _wait := 0

func _initialize() -> void:
	root.get_node("Places").set("autostart", false)
	root.get_node("Menu").queue_free()
	_scene = (load("res://scenes/places/depot.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(_scene)
	_scene.get_node("Player").set_process_input(false)
	# Variant by variant (each one builds on the one before), both views in each.
	var names: Array = VARIANTS.duplicate()
	if "check" in OS.get_cmdline_user_args():
		names.append("D0")
	for v: String in names:
		for i in VIEWS.size():
			_jobs.append([i, v])

func _process(_d: float) -> bool:
	_frames += 1
	if _frames == 2:
		# Borderless, or Windows cuts the title bar off the 1080 lines (too early in _initialize: it is ignored there).
		root.borderless = true
		root.size = SIZE
		root.position = Vector2i.ZERO
	if _frames < 40:
		return false
	if _frames == 40:
		# Freeze sky, dust and torch sway: all variants show the same moment.
		paused = true
		Engine.time_scale = 0.0
		for n in root.find_children("*", "CanvasLayer", true, false):
			if not n.is_in_group("retro_pass"):
				(n as CanvasLayer).visible = false
	if _wait == 0:
		if _jobs.is_empty():
			_finish()
			return true
		_apply_variant(_jobs[0][1])
		_aim(_jobs[0][0])
	_wait += 1
	if _wait >= 12:
		_wait = 0
		var job: Array = _jobs.pop_front()
		var img := root.get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		_shots["view%d_%s" % [job[0] + 1, job[1]]] = img
	return false

func _aim(i: int) -> void:
	var v: Array = VIEWS[i]
	var player := _scene.get_node("Player") as Node3D
	player.global_position = v[0] - Vector3(0, 1.7, 0)
	player.rotation = Vector3(0, deg_to_rad(v[1]), 0)
	var head := player.get_node("Head") as Node3D
	head.position = Vector3(0, 1.7, 0)
	head.rotation = Vector3(deg_to_rad(v[2]), 0, 0)
	for l in player.find_children("*", "Light3D", true, false):
		(l as Light3D).visible = v[3]
	for m in head.find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).visible = v[3]

func _apply_variant(v: String) -> void:
	if v == _applied:
		return
	_applied = v
	match v:
		"B":
			_picture()
		"C":
			_light()
		"D":
			_wobble()
		"D0":
			for s: Array in _swaps:
				(s[2] as ShaderMaterial).set_shader_parameter("wobble", 0.0)

func _picture() -> void:
	for p in get_nodes_in_group("retro_pass"):
		var cfg: Dictionary = (p.get("_cfg") as Dictionary).duplicate()
		cfg["minHeight"] = LINES
		cfg["maxHeight"] = LINES
		p.set("_cfg", cfg)
		var mat := p.get("_mat") as ShaderMaterial
		mat.set_shader_parameter("levels", LEVELS)
		mat.set_shader_parameter("strength", DITHER)
		p.call("_apply")

func _light() -> void:
	# Hard shadow edges: no filtering at all.
	RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_HARD)
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_HARD)
	(_scene.get_node("WorldEnvironment") as WorldEnvironment).environment.ambient_light_energy = AMBIENT
	var moon := _scene.get_node("Lights/Directional01") as DirectionalLight3D
	moon.light_energy = MOON_ENERGY
	moon.shadow_enabled = true
	# The painted light pools under these lamps would hide the real light.
	(_scene.get_node("Look/station/Mesh86") as Node3D).visible = false
	for p: Vector3 in LAMPS:
		var l := SpotLight3D.new()
		l.light_color = Palette.SODIUM_LAMP
		l.light_energy = LAMP_ENERGY
		l.spot_range = LAMP_RANGE
		l.spot_angle = LAMP_ANGLE
		l.spot_angle_attenuation = 0.4
		l.spot_attenuation = 1.0
		l.shadow_enabled = true
		l.shadow_blur = 0.0
		l.light_size = 0.0
		_scene.add_child(l)
		l.global_position = p
		l.rotation.x = -PI / 2.0

func _wobble() -> void:
	var shaders := {}
	var made := {}
	var skipped := 0
	for n in _scene.find_children("*", "MeshInstance3D", true, false):
		var m := n as MeshInstance3D
		if m.mesh == null:
			continue
		for i in m.mesh.get_surface_count():
			var src := m.get_active_material(i) as BaseMaterial3D
			if src == null:
				skipped += 1
				continue
			if not made.has(src):
				made[src] = _copy(src, shaders)
			_swaps.append([m, i, made[src]])
	var cut := {}
	var cut_count := 0
	for s: Array in _swaps:
		var m := s[0] as MeshInstance3D
		m.material_override = null
		if not cut.has(m):
			cut[m] = true
			if _cut_mesh(m):
				cut_count += 1
		m.set_surface_override_material(s[1], s[2])
	print("WOBBLE surfaces=%d materials=%d shaders=%d skipped=%d cut_meshes=%d" % [_swaps.size(), made.size(), shaders.size(), skipped, cut_count])

# Replaces the mesh (on this node only) with one whose textured triangles near the cameras have short edges.
func _cut_mesh(m: MeshInstance3D) -> bool:
	var box := m.global_transform * m.get_aabb()
	var near := false
	var textured := false
	for v: Array in VIEWS:
		near = near or box.grow(CUT_RADIUS).has_point(v[0])
	for i in m.mesh.get_surface_count():
		var src := m.mesh.surface_get_material(i) as BaseMaterial3D
		textured = textured or (src != null and src.albedo_texture != null)
	if not near or not textured or box.get_longest_axis_size() <= MAX_EDGE or m.skin != null:
		return false
	var out := ArrayMesh.new()
	for i in m.mesh.get_surface_count():
		var flat := SurfaceTool.new()
		flat.create_from(m.mesh, i)
		flat.deindex()
		var a := flat.commit_to_arrays()
		var pos: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var nor: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var uvs := PackedVector2Array() if a[Mesh.ARRAY_TEX_UV] == null else a[Mesh.ARRAY_TEX_UV] as PackedVector2Array
		var col := PackedColorArray() if a[Mesh.ARRAY_COLOR] == null else a[Mesh.ARRAY_COLOR] as PackedColorArray
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for t in range(0, pos.size(), 3):
			var todo: Array = [[]]
			for k in range(t, t + 3):
				todo[0].append([pos[k], nor[k], uvs[k] if not uvs.is_empty() else Vector2.ZERO, col[k] if not col.is_empty() else Color.WHITE])
			while not todo.is_empty():
				_cut_triangle(m.global_transform, todo.pop_back(), todo, st)
		out = st.commit(out)
	m.mesh = out
	return true

# Halves the longest edge (so two faces that share an edge are cut at the same point: no cracks), or keeps the triangle.
func _cut_triangle(xf: Transform3D, tri: Array, todo: Array, st: SurfaceTool) -> void:
	var p: Array[Vector3] = [xf * (tri[0][0] as Vector3), xf * (tri[1][0] as Vector3), xf * (tri[2][0] as Vector3)]
	var longest := 0
	for e in 3:
		if p[e].distance_to(p[(e + 1) % 3]) > p[longest].distance_to(p[(longest + 1) % 3]):
			longest = e
	var size := p[longest].distance_to(p[(longest + 1) % 3])
	var dist := INF
	for v: Array in VIEWS:
		dist = minf(dist, ((p[0] + p[1] + p[2]) / 3.0).distance_to(v[0]) - size)
	if size > MAX_EDGE and dist < CUT_RADIUS:
		var a: Array = tri[longest]
		var b: Array = tri[(longest + 1) % 3]
		var c: Array = tri[(longest + 2) % 3]
		var mid := [(a[0] + b[0]) * 0.5, (a[1] + b[1]).normalized(), (a[2] + b[2]) * 0.5, (a[3] as Color).lerp(b[3], 0.5)]
		todo.append([a, mid, c])
		todo.append([mid, b, c])
		return
	for v: Array in tri:
		st.set_normal(v[1])
		st.set_uv(v[2])
		st.set_color(v[3])
		st.add_vertex(v[0])

# The same surface with the wobble shader: colours, texture, vertex colours, transparency and culling are copied.
func _copy(src: BaseMaterial3D, shaders: Dictionary) -> ShaderMaterial:
	var modes: Array[String] = []
	modes.append(["cull_back", "cull_front", "cull_disabled"][src.cull_mode])
	if src.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
		modes.append("unshaded")
	if src.blend_mode == BaseMaterial3D.BLEND_MODE_ADD:
		modes.append("blend_add")
	if src.disable_fog:
		modes.append("fog_disabled")
	var alpha := ""
	match src.transparency:
		BaseMaterial3D.TRANSPARENCY_ALPHA:
			alpha = "ALPHA = c.a;"
		BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR:
			alpha = "ALPHA = c.a; ALPHA_SCISSOR_THRESHOLD = %f;" % src.alpha_scissor_threshold
		BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS:
			alpha = "ALPHA = c.a;"
			modes.append("depth_prepass_alpha")
	var key := ",".join(modes) + alpha
	if not shaders.has(key):
		var sh := Shader.new()
		sh.code = PS1.code.replace("//RENDER_MODE", "render_mode %s;" % ", ".join(modes)).replace("//ALPHA", alpha)
		shaders[key] = sh
	var out := ShaderMaterial.new()
	out.shader = shaders[key]
	out.render_priority = src.render_priority
	out.set_shader_parameter("albedo", src.albedo_color)
	if src.albedo_texture != null:
		out.set_shader_parameter("albedo_tex", src.albedo_texture)
		out.set_shader_parameter("albedo_tex_linear", src.albedo_texture)
	out.set_shader_parameter("tex_nearest", src.texture_filter in [BaseMaterial3D.TEXTURE_FILTER_NEAREST, BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS, BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS_ANISOTROPIC])
	out.set_shader_parameter("use_vertex_color", src.vertex_color_use_as_albedo)
	out.set_shader_parameter("vertex_color_srgb", src.vertex_color_is_srgb)
	out.set_shader_parameter("roughness", src.roughness)
	out.set_shader_parameter("metallic", src.metallic)
	out.set_shader_parameter("specular", src.metallic_specular)
	if src.emission_enabled:
		out.set_shader_parameter("emission", src.emission)
		out.set_shader_parameter("emission_energy", src.emission_energy_multiplier)
	out.set_shader_parameter("uv_scale", src.uv1_scale)
	out.set_shader_parameter("uv_offset", src.uv1_offset)
	out.set_shader_parameter("triplanar", src.uv1_triplanar)
	out.set_shader_parameter("triplanar_world", src.uv1_world_triplanar)
	out.set_shader_parameter("triplanar_sharpness", src.uv1_triplanar_sharpness)
	return out

func _finish() -> void:
	var dir := ProjectSettings.globalize_path(OUT)
	DirAccess.make_dir_recursive_absolute(dir)
	for i in VIEWS.size():
		var sheet := Image.create_empty(SIZE.x * 2, SIZE.y * 2, false, Image.FORMAT_RGB8)
		for k in VARIANTS.size():
			var img: Image = _shots["view%d_%s" % [i + 1, VARIANTS[k]]]
			img.save_png(dir + "view%d_%s.png" % [i + 1, VARIANTS[k]])
			var at := Vector2i((k % 2) * SIZE.x, (k / 2) * SIZE.y)
			sheet.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), at)
			_letter(sheet, VARIANTS[k], at + Vector2i(40, 40))
			print("SHOT view%d_%s %s black=%.0f%%" % [i + 1, VARIANTS[k], img.get_size(), _black(img) * 100.0])
		if _shots.has("view%d_D0" % (i + 1)):
			var d: Dictionary = (_shots["view%d_C" % (i + 1)] as Image).compute_image_metrics(_shots["view%d_D0" % (i + 1)], false)
			(_shots["view%d_D0" % (i + 1)] as Image).save_png("user://look_compare_view%d_D0.png" % (i + 1))
			print("CHECK view%d: C against D without wobble: %s" % [i + 1, d])
		sheet.save_png(dir + "sheet_view%d.png" % (i + 1))
	print("LOOK COMPARE OK")

# Share of nearly black pixels (brightest channel under 6%).
func _black(img: Image) -> float:
	var hits := 0
	var all := 0
	for y in range(0, img.get_height(), 9):
		for x in range(0, img.get_width(), 9):
			all += 1
			if img.get_pixel(x, y).v < 0.06:
				hits += 1
	return float(hits) / all

# A big letter drawn from a 5x7 grid on a dark plate, so no font is needed.
func _letter(img: Image, ch: String, at: Vector2i) -> void:
	const GLYPHS := {
		"A": ["01110", "10001", "10001", "11111", "10001", "10001", "10001"],
		"B": ["11110", "10001", "10001", "11110", "10001", "10001", "11110"],
		"C": ["01111", "10000", "10000", "10000", "10000", "10000", "01111"],
		"D": ["11110", "10001", "10001", "10001", "10001", "10001", "11110"],
	}
	const PX := 22
	img.fill_rect(Rect2i(at, Vector2i(7 * PX, 9 * PX)), Palette.NEAR_BLACK)
	for y in 7:
		for x in 5:
			if (GLYPHS[ch][y] as String)[x] == "1":
				img.fill_rect(Rect2i(at + Vector2i((x + 1) * PX, (y + 1) * PX), Vector2i(PX, PX)), Palette.TEXT_PAPER)
