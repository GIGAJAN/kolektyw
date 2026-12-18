# Picture of the temporary kloszard figures (#546); needs a real window, NOT --headless.
#   godot --path godot -s res://tools/bum_shot.gd -- <out.png> [front|back]
# A row of six men: the three room jacket colours standing, then crouching, different seeds, so the variety shows.
extends SceneTree

var _frames := 0
var _out := ""
var _view := "front"
var _cam: Camera3D

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	_out = a[0]
	if a.size() > 1:
		_view = a[1]
	root.get_node("Places").set("autostart", false)
	root.get_node("Menu").queue_free()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Palette.FOG_RAID
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Palette.DAYLIGHT_COLD
	env.ambient_light_energy = 0.45
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = Palette.FLASHLIGHT
	sun.light_energy = 0.9
	sun.rotation_degrees = Vector3(-35.0, -25.0, 0.0)
	root.add_child(sun)
	var ground := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(30.0, 0.2, 30.0)
	ground.mesh = box
	ground.position.y = -0.1
	ground.material_override = Palette.material("concrete_dark")
	root.add_child(ground)
	var cols: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/net.json"))["PLAYER_COLOURS"]
	for i in 6:
		var f := BumFigure.create(Palette.from_rgb_int(int(cols[i % 3]["jacket"])), i * 7919 + i % 3)
		f.position = Vector3((i - 2.5) * 1.1, 0.0, 0.0)
		f.set_crouched(i >= 3)
		root.add_child(f)
		f.snap()
	var cam := Camera3D.new()
	cam.fov = 40.0
	root.add_child(cam)
	match _view:
		"side":
			cam.position = Vector3(-4.2, 1.2, 0.0)
		"back":
			cam.position = Vector3(0.0, 1.4, 6.5)   # they face -Z: from +Z we see their backs and the sacks
		_:
			cam.position = Vector3(0.0, 1.4, -6.5)
	_cam = cam

func _process(_d: float) -> bool:
	_frames += 1
	if _frames == 2:
		if current_scene != null:
			current_scene.queue_free()   # the cellar and its HUD are not part of the picture
		_cam.look_at(Vector3(0.0, 0.85, 0.0))   # needs the tree, so not in _initialize
		_cam.make_current()
	if _frames == 25:
		root.get_texture().get_image().save_png(_out)
		print("SHOT saved ", _out)
		quit(0)
	return false
