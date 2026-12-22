# Photos of depot 6 things for before/after checks (#810): in the map with the game's own torch, or alone on grey.
# Needs a real window (NOT --headless). Run all cameras in one go: the first frame alone takes 30-60 s in the cloud.
#
# Cloud (repo root):
#   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 854x480x24" godot --path godot --audio-driver Dummy --rendering-driver vulkan --resolution 854x480 --fixed-fps 30 -s res://tools/depot6_prop_shots.gd -- out=/tmp/shots/after cams=res://tools/depot6_prop_shots_cars.json studio=cars
# A person's PC (nothing shows on the screen):
#   python godot/tools/quiet.py --resolution 854x480 --fixed-fps 30 -s res://tools/depot6_prop_shots.gd -- out=C:/shots/after cams=res://tools/depot6_prop_shots_cars.json studio=cars
# --fixed-fps keeps flickering lamps in step between two runs. Put two runs side by side with tools/before_after.py.
#
# Arguments after "--":
#   out=<folder>/<prefix>          required; pictures are <prefix>_<camera>_<mode>.png and <prefix>_studio_<set>.png
#   cams=<file.json>               {"cameras": [{"name", "from": [x,y,z], "to": [x,y,z], "mode"}]}
#   cam=name:ex,ey,ez:tx,ty,tz[:mode]   one more camera, may be repeated
#   only=name,name                 take only these cameras
#   studio=<set>[:piece,piece]     front, side, back and black silhouette of pieces of data/depot6/props_<set>
# mode (join several with "+", default scene): scene = the map's lights, torch off; torch = the same plus the game's torch;
# torch_only = every other light and the ambient off (put back afterwards).
extends SceneTree

const MODES := ["scene", "torch", "torch_only"]
const MAP := "res://scenes/places/depot6.tscn"
const WARMUP_FRAMES := 40  # the hands settle and the torch takes its place at their lens
const SETTLE_FRAMES := 5
const STUDIO_FOV := 35.0
const STUDIO_VIEWS := [["front (+z)", Vector3(0, 0, 1), false], ["side (+x)", Vector3(1, 0, 0), false], ["back (-z)", Vector3(0, 0, -1), false], ["silhouette", Vector3(1, 0, 0), true]]

var _out := ""
var _cams: Array = []  # [name, from, to, [modes]]
var _studio_set := ""
var _studio_pieces: Array = []

func _initialize() -> void:
	root.get_node("Places").set("autostart", false)
	root.get_node("Menu").queue_free()
	_run()

func _run() -> void:
	await process_frame  # the tree is up: the menu is gone, global transforms work
	if not _read_args():
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out.get_base_dir())
	if _studio_set != "":
		await _studio()
	if not _cams.is_empty():
		await _map_shots()
	print("DEPOT6 PROP SHOTS OK")
	quit(0)

# --- arguments: everything is checked before the slow map load ---

func _fail(msg: String) -> bool:
	push_error("depot6_prop_shots: " + msg)
	return false

func _read_args() -> bool:
	if DisplayServer.get_name() == "headless":
		return _fail("needs a window: no --headless (see the header)")
	var only: PackedStringArray = []
	for a in OS.get_cmdline_user_args():
		var key := a.get_slice("=", 0)
		var value := a.substr(key.length() + 1)
		match key:
			"out":
				_out = value
			"only":
				only = value.split(",", false)
			"cams":
				var data = JSON.parse_string(FileAccess.get_file_as_string(value))
				if not (data is Dictionary) or not (data.get("cameras") is Array):
					return _fail("cannot read cameras from " + value)
				for c in data["cameras"]:
					if not (c is Dictionary) or not c.has("name") or not (c.get("from") is Array) or not (c.get("to") is Array):
						return _fail("a camera needs name, from, to: " + str(c))
					if not _add_cam(String(c["name"]), c["from"], c["to"], String(c.get("mode", "scene"))):
						return false
			"cam":
				var p := value.split(":")
				if p.size() < 3 or p.size() > 4:
					return _fail("cam=name:ex,ey,ez:tx,ty,tz[:mode], got " + value)
				for i in [1, 2]:
					for n in p[i].split(","):
						if not n.is_valid_float():
							return _fail("not a number in " + value)
				if not _add_cam(p[0], Array(p[1].split_floats(",")), Array(p[2].split_floats(",")), p[3] if p.size() == 4 else "scene"):
					return false
			"studio":
				_studio_set = value.get_slice(":", 0)
				if not FileAccess.file_exists("res://data/depot6/props_%s.json" % _studio_set):
					return _fail("unknown set " + _studio_set)
				var pieces := Depot6Shapes._load(_studio_set)
				_studio_pieces = Array(value.get_slice(":", 1).split(",", false)) if value.contains(":") else pieces.keys()
				for piece in _studio_pieces:
					if not pieces.has(piece):
						return _fail("no piece %s in set %s (it has %s)" % [piece, _studio_set, ", ".join(pieces.keys())])
			_:
				return _fail("unknown argument " + a)
	if _out == "":
		return _fail("say where to save: out=<folder>/<prefix>")
	if not only.is_empty():
		var names := _cams.map(func(c): return c[0])
		for n in only:
			if not names.has(n):
				return _fail("unknown camera " + n)
		_cams = _cams.filter(func(c): return only.has(c[0]))
	if _cams.is_empty() and _studio_set == "":
		return _fail("nothing to do: give cams=, cam= or studio=")
	return true

func _add_cam(cam_name: String, from: Array, to: Array, mode: String) -> bool:
	if from.size() != 3 or to.size() != 3:
		return _fail("camera %s: from and to need 3 numbers" % cam_name)
	var modes := mode.split("+")
	for m in modes:
		if not MODES.has(m):
			return _fail("camera %s: unknown mode %s" % [cam_name, m])
	var eye := Vector3(from[0], from[1], from[2])
	var target := Vector3(to[0], to[1], to[2])
	if eye.distance_to(target) < 0.01:
		return _fail("camera %s looks at itself" % cam_name)
	_cams.append([cam_name, eye, target, modes])
	return true

# --- shots in the map, through the player's own camera and torch ---

func _map_shots() -> void:
	var map := (load(MAP) as PackedScene).instantiate() as Node3D
	root.add_child(map)
	current_scene = map
	var player := map.get_node("Player") as Node3D
	player.set_process_input(false)
	player.set_process_unhandled_input(false)
	player.set_physics_process(false)  # stays where it is put; _process still places the torch in the hand
	var head := player.get_node("Head") as Node3D
	var camera := head.get_node("Camera3D") as Camera3D
	var torch := camera.get_node("Flashlight") as SpotLight3D  # the game's light, set up by player.gd in _ready
	torch.visible = true
	for i in WARMUP_FRAMES:
		await process_frame
	paused = true  # people and flickering lamps stand still from here on
	for v in player.find_children("*", "SubViewport", true, false):
		(v as SubViewport).render_target_update_mode = SubViewport.UPDATE_DISABLED  # the hands: hidden, and not counted
	print("TORCH energy %.3f range %.2f angle %.2f colour #%s decay %.2f edge %.3f at %v" % [torch.light_energy, torch.spot_range,
		torch.spot_angle, torch.light_color.to_html(false), torch.spot_attenuation, torch.spot_angle_attenuation, torch.position])
	for c in _cams:
		var eye: Vector3 = c[1]
		var dir := (c[2] as Vector3 - eye).normalized()
		player.rotation = Vector3(0, atan2(-dir.x, -dir.z), 0)
		head.rotation = Vector3(asin(dir.y), 0, 0)
		player.global_position += eye - camera.global_position
		map.call("update_cells")
		camera.make_current()
		for mode: String in c[3]:
			torch.visible = mode != "scene"
			var dark := _darken(torch) if mode == "torch_only" else []
			await _capture("%s_%s" % [c[0], mode])
			for d in dark:
				(d[0] as Object).set(d[1], d[2])

# Everything but the torch off; returns [object, property, old value] to put back.
func _darken(torch: Light3D) -> Array:
	var undo: Array = []
	for l in root.find_children("*", "Light3D", true, false):
		if l != torch:
			undo.append([l, "visible", l.visible])
			l.visible = false
	for w in root.find_children("*", "WorldEnvironment", true, false):
		var env := (w as WorldEnvironment).environment
		undo.append([env, "ambient_light_source", env.ambient_light_source])
		env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	return undo

func _hide_ui() -> void:
	for l in root.find_children("*", "CanvasLayer", true, false):
		if not l.is_in_group("retro_pass") and not l.has_meta("caption"):
			(l as CanvasLayer).visible = false

# Draws and triangles are the whole frame's, the retro pass included.
func _frame_image(label: String) -> Image:
	_hide_ui()
	var caption: CanvasLayer = null
	if label != "":
		caption = _caption(label)
	for i in SETTLE_FRAMES:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	if caption != null:
		caption.free()
	return img

func _print_shot(shot: String) -> void:
	print("SHOT %s draws %d tris %d" % [shot, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])

func _capture(shot: String) -> void:
	var img := await _frame_image("")
	_print_shot(shot)
	_save(img, "%s_%s.png" % [_out, shot])

func _save(img: Image, path: String) -> void:
	if img.save_png(path) != OK:
		push_error("depot6_prop_shots: cannot write " + path)
		quit(1)

# --- studio: pieces alone on grey, one row per piece ---

func _caption(text: String) -> CanvasLayer:
	var layer := CanvasLayer.new()
	var label := Label.new()
	label.text = text
	label.position = Vector2(12, 8)
	label.add_theme_font_size_override("font_size", 28)
	layer.add_child(label)
	root.add_child(layer)
	layer.set_meta("caption", true)  # survives _hide_ui
	return layer

func _studio() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Palette.CONCRETE
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.6
	we.environment = env
	stage.add_child(we)
	var cam := Camera3D.new()
	cam.fov = STUDIO_FOV
	stage.add_child(cam)
	cam.make_current()
	var sun := DirectionalLight3D.new()  # rides on the camera: every side is lit the same way
	sun.rotation = Vector3(deg_to_rad(-35.0), deg_to_rad(-30.0), 0)
	cam.add_child(sun)
	var black := StandardMaterial3D.new()
	black.albedo_color = Color.BLACK
	black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var sheet: Image
	for row in _studio_pieces.size():
		var piece: String = _studio_pieces[row]
		var zone := Depot6Zone.new("studio", {}, 0.0)
		Depot6Shapes.place(zone, _studio_set, piece, {"o": Vector2.ZERO, "uv": Vector2(1, 0), "vv": Vector2(0, 1), "fy": 0.0})
		var holder := Node3D.new()
		stage.add_child(holder)
		Depot6Shapes.merge(zone, holder, 0.0, 0.0, false)
		var meshes := holder.find_children("*", "MeshInstance3D", true, false)
		var box := AABB()
		for i in meshes.size():
			var mi := meshes[i] as MeshInstance3D
			var b: AABB = mi.global_transform * mi.get_aabb()
			box = b if i == 0 else box.merge(b)
		print("PIECE %s size %v" % [piece, box.size])
		for col in STUDIO_VIEWS.size():
			var view: Array = STUDIO_VIEWS[col]
			for mi in meshes:
				(mi as MeshInstance3D).material_override = black if view[2] else null
			_frame_piece(cam, box, view[1])
			var img := await _frame_image("%s  %s" % [piece, view[0]])
			_print_shot("studio_%s_%s" % [piece, view[0].get_slice(" ", 0)])
			img.resize(img.get_width() / 2, img.get_height() / 2, Image.INTERPOLATE_LANCZOS)
			if sheet == null:
				sheet = Image.create_empty(img.get_width() * STUDIO_VIEWS.size(), img.get_height() * _studio_pieces.size(), false, Image.FORMAT_RGB8)
			sheet.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i(col * img.get_width(), row * img.get_height()))
		holder.free()
	_save(sheet, "%s_studio_%s.png" % [_out, _studio_set])
	stage.free()

# Level view from direction `from`, far enough for the piece's bounds to fit the frame with a small margin.
func _frame_piece(cam: Camera3D, box: AABB, from: Vector3) -> void:
	var half := box.size * 0.5
	var across := Vector3.UP.cross(from).abs()
	var view := root.get_visible_rect().size
	var t := tan(deg_to_rad(STUDIO_FOV * 0.5))
	var dist := maxf(half.y / t, half.dot(across) / (t * view.x / view.y)) * 1.2 + half.dot(from.abs())
	cam.look_at_from_position(box.get_center() + from * dist, box.get_center())
