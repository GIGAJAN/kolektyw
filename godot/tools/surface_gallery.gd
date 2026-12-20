# Gallery of the whole-object surface materials (#616): every material as a 16 x 3 m wall and a 16 x 6 m top, straight on, 40 px/m (shown 2x),
# one picture per material in <out_dir>. Needs a renderer: xvfb-run -a godot --path godot --rendering-driver vulkan -s res://tools/surface_gallery.gd -- <out_dir> [filter]
extends SceneTree

const Merge := preload("res://scripts/depot6/mesh_merge.gd")
const NAMES := ["js:js_concrete", "js:js_concrete_dark", "js:js_plaster", "js:js_fence", "js:js_wood", "js:js_wood_dark", "js:js_steel_dark", "js:js_loco_green",
	"js:js_wagon_red", "js:js_rust", "js:js_roof_rust", "js:js_tar", "ps1:grating_deck", "ps1:sheet_galvanized", "js:js_wagon_red_heavy"]

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var out: String = a[0]
	var filt: String = a[1] if a.size() > 1 else ""
	DirAccess.make_dir_recursive_absolute(out)
	for key in NAMES:
		if filt != "" and not key.contains(filt):
			continue
		var img := await _shot(key, true)
		var top := await _shot(key, false)
		var sheet := Image.create(img.get_width(), img.get_height() + top.get_height() + 4, false, Image.FORMAT_RGB8)
		sheet.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i.ZERO)
		sheet.blit_rect(top, Rect2i(Vector2i.ZERO, top.get_size()), Vector2i(0, img.get_height() + 4))
		sheet.resize(sheet.get_width() * 2, sheet.get_height() * 2, Image.INTERPOLATE_NEAREST)
		sheet.save_png("%s/%s.png" % [out, key.replace(":", "_")])
		print("GALLERY ", key)
	quit(0)

func _shot(key: String, wall: bool) -> Image:
	var w := 16.0
	var h := 3.0 if wall else 6.0
	var vp := SubViewport.new()
	vp.size = Vector2i(int(w * 40), int(h * 40))
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.msaa_3d = Viewport.MSAA_DISABLED
	root.add_child(vp)
	var scene := Node3D.new()
	vp.add_child(scene)
	var merge := Merge.new()
	merge.cell = 7.0
	for ix in 2:
		var x0 := w * ix / 2.0
		var x1 := w * (ix + 1) / 2.0
		if wall:
			merge.begin_object(Vector3(0, 0, -0.4), Vector3(w, h, 0), 0.37)
			merge.box(x0, x1, 0.0, h, -0.4, 0.0, key)
		else:
			merge.begin_object(Vector3(0, -0.3, 0), Vector3(w, 0, h), 0.37)
			merge.box(x0, x1, -0.3, 0.0, 0.0, h, key)
		merge.end_object()
	merge.build(scene, 0.0, 0.0, false)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1, 1, 1)
	env.ambient_light_energy = 0.4
	var we := WorldEnvironment.new()
	we.environment = env
	scene.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = false
	scene.add_child(sun)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.size = h
	cam.far = 200.0
	scene.add_child(cam)
	if wall:
		cam.transform = Transform3D(Basis.looking_at(Vector3(0, 0, -1), Vector3.UP), Vector3(w * 0.5, h * 0.5, 50.0))
		sun.rotation_degrees = Vector3(-45, 0, 0)
	else:
		cam.transform = Transform3D(Basis.looking_at(Vector3.DOWN, Vector3(0, 0, -1)), Vector3(w * 0.5, 50.0, h * 0.5))
		sun.rotation_degrees = Vector3(-60, 0, 0)
	for _i in 10:
		await process_frame
	var img := vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	vp.queue_free()
	return img
